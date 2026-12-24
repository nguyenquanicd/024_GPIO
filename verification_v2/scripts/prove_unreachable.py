#!/usr/bin/env python3
"""Prove that the toggle points no test hits cannot be hit.

Input: logs/coverage/toggle_coverage_misses.csv of run_cov.py.  Every point of that file must be
proven in every configuration that has it; the point list is not written in this script.

A bit that is never 1 has neither a 0->1 nor a 1->0 edge.  For each configuration, on the
flattened netlist (yosys-slang, no optimisation that uses don't-care conditions):
  net       SAT proof that the bit is 0 for every input and EVERY value of every flop, reachable
            or not (one combinational step, no assumption, so the proof cannot be vacuous)
  flop bit  the same proof for its D input, and the asynchronous reset value is 0
Controls: address bits that do toggle must give a counterexample in the same run.

Usage: prove_unreachable.py --build-dir <dir> [--jobs 4] [--rtl <copy of rtl_v2>]
Exit code: 0 every point proven and every control refuted, 1 otherwise.
Tool: yosys (slang plugin) on PATH (OSS CAD Suite)."""
import argparse, collections, concurrent.futures as cf, csv, json, pathlib, re, subprocess, sys
import run_tb as rt

# bits hit by the regression: the solver must find a value 1 for each of them
CONTROLS = [("w_reg_wr_addr", b) for b in range(2, 10)] + [("w_reg_rd_addr", b) for b in range(2, 16)]


def points(path):
    """{configuration: {(net, bit)}} and the number of points"""
    need, n = collections.defaultdict(set), 0
    for r in csv.DictReader(open(path, newline="")):
        m = re.fullmatch(r"(\w+)\[(\d+)\]:(0->1|1->0)", r["point"])
        if not m:
            raise SystemExit(f"point form not supported: {r['point']}")
        inst = r["instance"].removeprefix("TOP.m_gpio_top").lstrip(".")
        for c in r["configurations"].split():
            need[c].add((f"{inst}.{m[1]}" if inst else m[1], int(m[2])))
        n += 1
    return need, n


def yosys(bd, name, script):
    ys, log = bd / f"{name}.ys", bd / f"{name}.log"
    ys.write_text(script)
    r = subprocess.run(["yosys", "-s", str(ys)], capture_output=True, text=True)
    log.write_text(r.stdout + r.stderr)
    if r.returncode:
        raise SystemExit(f"yosys failed, see {log}\n{(r.stdout + r.stderr)[-800:]}")
    return r.stdout


def prove(bd, rtl, cfg, need):
    design, _ = rt.read_filelist(rt.RTL / "filelist.f")
    base = rt.RTL.resolve()
    design = [rtl / p.resolve().relative_to(base) if p.resolve().is_relative_to(base) else p for p in design]
    src = [p.as_posix() for p in sorted(rt.CELLS.glob("VLSIT_CELL_*.sv")) + design]
    gen = [f"-G PARA_{k}={v}" for k, v in rt.CFGS[cfg].items()]
    il, js = (bd / f"{cfg}.il").as_posix(), (bd / f"{cfg}.json").as_posix()
    yosys(bd, f"{cfg}_read", f"plugin -i slang\nread_slang --top m_gpio_top -D VLSIT_SYNTHESIS {' '.join(gen + src)}\n"
          f"proc\nflatten\nwrite_rtlil {il}\nwrite_json {js}\n")
    top = json.loads(pathlib.Path(js).read_text())["modules"]["m_gpio_top"]
    nets = {n: v["bits"] for n, v in top["netnames"].items()}
    flop = {}                                   # Q bit -> (D bit, reset value or None, cell type)
    for c in top["cells"].values():
        if "Q" in c["connections"] and "D" in c["connections"]:
            # $aldff: the front end writes an asynchronous reset as a load of the value AD
            rv = {"$adff": c["parameters"].get("ARST_VALUE", "")[::-1],
                  "$aldff": c["connections"].get("AD")}.get(c["type"])
            for i, (q, d) in enumerate(zip(c["connections"]["Q"], c["connections"]["D"])):
                flop[q] = (d, rv[i] if rv else None, c["type"])
    names = collections.defaultdict(list)       # bit -> its names, to refer to a D input
    for n, bits in nets.items():
        if "$" not in n:
            for i, b in enumerate(bits):
                names[b].append((n, i))
    todo, res = [], {}
    for n, i in sorted(need):
        b = nets[n][i]                          # KeyError: the net is not in the netlist, stop
        if b in flop:
            d, rv, typ = flop[b]
            if rv != "0" or not names[d]:           # only $adff and $aldff have a value here
                res[n, i] = f"FAIL flop {typ} reset {rv}"
                continue
            todo.append(((n, i), names[d][0], "flop: D proven 0, reset value 0"))
        else:
            todo.append(((n, i), (n, i), "net proven 0"))
    jobs = [("P", k, t) for k, t, _ in todo] + [("C", c, c) for c in CONTROLS]
    ys = [f"read_rtlil {il}", "setundef -undriven -anyseq", "cd m_gpio_top"]
    # only the logic in front of these nets, cut at the flops: a flop output is a free value
    ys += ["select -set t " + " ".join(sorted({f"w:{n}" for _, _, (n, _) in jobs})),
           "select @t %ci*:-$adff,$dff,$adffe,$dffe,$sdff,$aldff,$dlatch,$adlatch"]
    for j, (_, _, (n, i)) in enumerate(jobs):
        ys += [f"log @@{j}", f"sat -ignore_unknown_cells -prove {n}[{i}] 1'0"]
    out = yosys(bd, f"{cfg}_sat", "\n".join(ys) + "\n")
    verdict = {}
    for part in re.split(r"^@@", out, flags=re.M)[1:]:
        j = int(re.match(r"\d+", part)[0])
        verdict[j] = "proven" if "no model found: SUCCESS" in part else "refuted" if "model found: FAIL" in part else "?"
    how = {k: h for k, _, h in todo}
    ctl = 0
    for j, (kind, k, _) in enumerate(jobs):
        v = verdict.get(j, "?")
        if kind == "P":
            res[k] = how[k] if v == "proven" else f"FAIL {v}"
        else:
            ctl += v == "refuted"
    return res, ctl


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--build-dir", required=True)
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--rtl", type=pathlib.Path, default=rt.RTL, help="RTL folder, for a mutant copy")
    ap.add_argument("--misses", type=pathlib.Path, default=rt.VDIR / "logs/coverage/toggle_coverage_misses.csv")
    ap.add_argument("--configs", nargs="*", help="only these configurations, for a mutant copy")
    a = ap.parse_args()
    bd = pathlib.Path(a.build_dir).resolve(); bd.mkdir(parents=True, exist_ok=True)
    need, npt = points(a.misses)
    with cf.ThreadPoolExecutor(a.jobs) as ex:
        fut = {c: ex.submit(prove, bd, a.rtl.resolve(), c, need[c]) for c in sorted(a.configs or need)}
        res = {c: f.result() for c, f in fut.items()}
    bad, allbits = 0, set()
    for c, (r, ctl) in res.items():
        fail = {k: v for k, v in r.items() if v.startswith("FAIL")}
        missing = need[c] - set(r)
        allbits |= set(r)
        flops = sum(v.startswith("flop") for v in r.values())
        bad += len(fail) + len(missing) + (ctl != len(CONTROLS))
        print(f"{'ok  ' if not fail and not missing and ctl == len(CONTROLS) else 'FAIL'} {c:10} "
              f"bits proven {len(r) - len(fail)} of {len(need[c])} (nets {len(r) - flops - len(fail)}, flops {flops}); "
              f"controls refuted {ctl} of {len(CONTROLS)}")
        for (n, i), v in sorted(fail.items()):
            print(f"       {n}[{i}]: {v}")
    print(f"points {npt}, distinct bits {len(allbits)}, configurations {len(res)}")
    print("RESULT: " + ("every point proven unreachable" if not bad else f"{bad} FAILURES"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
