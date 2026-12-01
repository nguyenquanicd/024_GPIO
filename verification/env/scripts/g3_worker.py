"""Compile the G3 directed harness or run the counter formal obligation."""
import json
from pathlib import Path
import subprocess
import sys

from run_bounded_pilot import ROOT, sha as pilot_sha

TOOL = Path("C:/Tools/oss-cad-suite/bin")
TASK, RUN = sys.argv[1], Path(sys.argv[2])


def call(name, argv):
    argv = [str(x) for x in argv]
    with (RUN / (name + ".log")).open("wb") as stream:
        result = subprocess.run(argv, cwd=ROOT, stdout=stream, stderr=subprocess.STDOUT, timeout=75)
    with (RUN / "commands.jsonl").open("a", encoding="utf-8") as stream:
        stream.write(json.dumps({"stage": name, "argv": argv, "cwd": str(ROOT),
                                 "exit": result.returncode, "timeout_s": 75}) + "\n")
    return result.returncode


if TASK in {"counter_base", "counter_induction"}:
    prepared = ROOT / "sim/runs/gpio_g3_counter_prove_02"
    prior = json.loads((prepared / "invocation.json").read_text(encoding="utf-8"))
    for name, digest in prior["inputs_sha256"].items():
        if name.startswith("rtl\\") or name.endswith("props_g3_counter.svh"):
            if pilot_sha(ROOT / name) != digest:
                raise SystemExit("Counter proof input differs from prepared model: " + name)
    model = prepared / "formal/run_prove/model/design_smt2.smt2"
    from shutil import copyfile
    retained_model = RUN / "design_smt2.smt2"
    copyfile(model, retained_model)
    (RUN / "model_sha256.txt").write_text(pilot_sha(retained_model) + "\n", encoding="utf-8")
    flags = ["-i"] if TASK == "counter_induction" else []
    sys.exit(call("formal", [
        TOOL / "yosys-smtbmc.exe", "-s", "z3", "--presat", "--noprogress",
        *flags, "-t", "4", "--dump-vcd", RUN / "counterexample.vcd", retained_model,
    ]))

if TASK.startswith("formal_"):
    method = TASK.removeprefix("formal_")
    sys.exit(call("formal", [
        sys.executable, "-B", ROOT / "verification/formal/run_formal.py", ROOT / "rtl",
        RUN / "formal", "--task", method, "--depth", "12" if method == "cover" else "4",
        "--props", ROOT / "sim/formal/props_g3_counter.svh",
    ]))

sources = sorted((ROOT / "rtl").glob("*.sv"))
mutations = {
    "mutant_fifo": (
        "m_legacy_gpio_wrap.sv",
        {
            "w_gpio_cap_wr & ~w_gpio_cap_full;":
                "w_gpio_cap_wr & (~w_gpio_cap_full | w_gpio_dma_pop);",
            "w_gpio_cap_wr & w_gpio_cap_full;":
                "w_gpio_cap_wr & w_gpio_cap_full & ~w_gpio_dma_pop;",
        },
        "CHECK_FAIL post-collision status",
    ),
    "mutant_ovr": (
        "m_legacy_gpio_csr.sv",
        {"assign w_gpio_cap_sts_ovr_nxt = ":
         "assign w_gpio_cap_sts_ovr_nxt = (w_we_gpio_cap_sts && reg_wmask[1] && reg_wdata[1]) ? 1'b0 : "},
        "CHECK_FAIL overrun must win over concurrent W1C",
    ),
    "mutant_irq": (
        "m_legacy_gpio_csr.sv",
        {"assign w_gpio_raw_int_intr0_nxt = ":
         "assign w_gpio_raw_int_intr0_nxt = (w_we_gpio_raw_int && reg_wmask[0] && reg_wdata[0]) ? 1'b0 : "},
        "CHECK_FAIL IRQ remains set while injection is active",
    ),
    "mutant_apb": (
        "m_legacy_gpio_csr.sv",
        {"assign o_apb_pready = reg_pready;\n\n    end\n  endgenerate":
         "assign o_apb_pready = i_apb_psel && i_apb_penable;\n\n    end\n  endgenerate"},
        "CHECK_FAIL APB first ACCESS is wait",
    ),
}
if TASK in mutations:
    filename, changes, signature = mutations[TASK]
    original = ROOT / "rtl" / filename
    text = original.read_text(encoding="utf-8")
    for before, after in changes.items():
        if text.count(before) != 1:
            raise SystemExit("Mutation source is ambiguous.")
        text = text.replace(before, after)
    mutant = RUN / original.name
    mutant.write_text(text, encoding="utf-8")
    (RUN / "mutation.json").write_text(
        json.dumps({"changes": changes, "expected_failure": signature}, indent=2),
        encoding="utf-8",
    )
    sources = [mutant if p == original else p for p in sources]
compiled = RUN / "gpio_g3.vvp"
rc = call("compile", [
    TOOL / "iverilog.exe", "-g2012", "-s", "tb_gpio_g3", "-o", compiled,
    *sources, ROOT / "sim/tb/tb_gpio_g3.sv",
])
if rc:
    sys.exit(2)
rc = call("sim", [TOOL / "vvp.exe", compiled])
logs = (RUN / "sim.log").read_text(encoding="utf-8", errors="replace")
for line in logs.splitlines():
    if line.startswith(("COV_", "TB_RESULT:", "CHECK_FAIL")) or "TB_RESULT:" in line:
        print(line)
if TASK in mutations:
    detected = (rc == 1 and signature in logs and
                "TB_RESULT: FAIL gpio_g3" in logs)
    print("MUTANT_RESULT:", "KILLED" if detected else "UNQUALIFIED")
    sys.exit(0 if detected else 1)
sys.exit(0 if rc == 0 and logs.count("TB_RESULT: PASS gpio_g3") == 1 and "CHECK_FAIL" not in logs else 1)
