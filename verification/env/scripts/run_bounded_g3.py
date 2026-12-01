"""Admit one GPIO G3 job under the already approved Windows memory cap."""
import ctypes as c
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

import run_bounded_pilot as pilot

TASKS = {"sim", "formal_prove", "formal_cover", "mutant_fifo", "counter_base", "counter_induction", "mutant_ovr", "mutant_irq", "mutant_apb"}


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in TASKS or not sys.argv[2].replace("_","").isalnum():
        raise SystemExit("Usage: run_bounded_g3.py TASK NEW_RUN_ID. Tasks: " + ", ".join(sorted(TASKS)))
    task, run_id = sys.argv[1:]
    approved = json.loads(pilot.BUDGET.read_text(encoding="utf-8"))
    if approved["review"]["decision"] != "approved":
        raise SystemExit("Budget is not approved.")
    limits = approved["limits"]
    ram = limits["reserved_host_ram_bytes"]
    cap = limits["simulation_ram_budget_bytes"]
    disk = limits["disk_stop_free_bytes"]
    output = limits["expected_max_run_output_bytes"]
    before_ram = pilot.available_ram()
    before_disk = shutil.disk_usage(pilot.RUNS).free
    if before_ram < ram + cap or before_disk < disk + output:
        raise SystemExit(f"NOT RUN: host RAM={before_ram}, free disk={before_disk}.")
    run = pilot.RUNS / run_id
    run.mkdir()
    scratch = run / "tmp"
    scratch.mkdir()
    bin_dir = Path("C:/Tools/oss-cad-suite/bin")
    lib_dir = bin_dir.parent / "lib"
    env = os.environ.copy()
    env["PATH"] = os.pathsep.join([str(bin_dir), str(lib_dir), env.get("PATH","")])
    env["TMP"] = env["TEMP"] = str(scratch)
    env["PYTHONDONTWRITEBYTECODE"] = "1"
    cmd = [sys.executable, "-B", str(pilot.ROOT / "sim/scripts/g3_worker.py"), task, str(run)]
    source_paths = [
        *sorted((pilot.ROOT / "rtl").glob("*.sv")), *sorted((pilot.ROOT / "spec").glob("*v2.7.docx")),
        pilot.BUDGET, Path(pilot.__file__), Path(__file__),
        pilot.ROOT / "sim/scripts/g3_worker.py", pilot.ROOT / "sim/tb/tb_gpio_g3.sv",
        pilot.ROOT / "sim/formal/props_g3_counter.svh", pilot.ROOT / "verification/formal/run_formal.py",
    ]
    hashes = {str(p.relative_to(pilot.ROOT)): pilot.sha(p) for p in source_paths}
    pilot.write_json(run / "invocation.json", {
        "task": task, "argv": cmd, "cwd": str(pilot.ROOT), "timeout_s": 85,
        "configuration": "cfg_default", "seed": 1, "inputs_sha256": hashes,
        "env": {"TMP": str(scratch), "TEMP": str(scratch),
                "PATH_prefix": [str(bin_dir),str(lib_dir)], "PYTHONDONTWRITEBYTECODE": "1"},
    })
    handle = pilot.create_job(None,None)
    pilot.assert_win(handle)
    config = pilot.ExtendedLimits()
    config.basic.flags = 0x0200 | 0x2000
    config.job_limit = cap
    reason = ""
    rc = 2
    minimum = before_ram
    started = time.monotonic()
    try:
        pilot.assert_win(pilot.set_job(handle,9,c.byref(config),c.sizeof(config)))
        with (run / "supervisor.log").open("wb") as stream:
            child = subprocess.Popen(cmd,cwd=pilot.ROOT,env=env,stdout=stream,
                                     stderr=subprocess.STDOUT,creationflags=0x00000004)
            try:
                pilot.assert_win(pilot.assign_job(handle,int(child._handle)))
                if pilot.resume(int(child._handle)) != 0:
                    raise RuntimeError("Unable to resume the assigned child")
                while child.poll() is None:
                    minimum = min(minimum,pilot.available_ram())
                    if minimum < ram:
                        reason = "host RAM floor"
                    elif shutil.disk_usage(run).free < disk or pilot.size(run) >= output:
                        reason = "disk guard"
                    elif time.monotonic()-started >= 85:
                        reason = "timeout"
                    if reason:
                        pilot.assert_win(pilot.terminate_job(handle,124))
                        break
                    time.sleep(.05)
                rc = child.wait(timeout=15)
            finally:
                if child.poll() is None:
                    child.kill()
                    child.wait(timeout=15)
                pilot.assert_win(pilot.query_job(handle,9,c.byref(config),c.sizeof(config),None))
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        reason = str(error)
    finally:
        pilot.close_handle(handle)
        pilot.write_json(run / "resource_usage.json", {
            "task": task, "command_exit": rc, "stop_reason": reason,
            "elapsed_seconds": round(time.monotonic()-started,3), "concurrent_jobs": 1,
            "peak_job_committed_bytes":config.peak_job,"job_limit_bytes":cap,
            "host_available_before_bytes":before_ram,"host_available_min_sampled_bytes":minimum,
            "host_available_after_bytes":pilot.available_ram(),"host_reserve_bytes":ram,
            "disk_free_before_bytes":before_disk,"disk_free_after_bytes":shutil.disk_usage(run).free,
            "run_bytes_before_final_record":pilot.size(run),"output_budget_bytes":output,
            "waveform":"No default waveform. Formal cover witness, if produced, is retained.",
            "input_files_unchanged":all(pilot.sha(pilot.ROOT / n) == digest for n,digest in hashes.items()),
        })
    print(task, rc, config.peak_job, reason, run)
    return rc if not reason else 2


if __name__ == "__main__":
    sys.exit(main())
