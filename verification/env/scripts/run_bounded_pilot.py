"""Run the approved GPIO pilot inside a hard Windows process-tree memory limit."""
import ctypes as c
from ctypes import wintypes as w
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
RUNS = ROOT / "sim/runs"
BUDGET = ROOT / "sim/env/resource_budget.json"
CASES = (
    "t_combined_pixel_stream",
    "t_combined_apb_background",
    "t_combined_reset_in_flight",
    "t_csr_async_access",
)


class MemoryStatus(c.Structure):
    _fields_ = [("size", w.DWORD), ("load", w.DWORD)] + [
        (name, c.c_uint64) for name in
        ("total", "available", "page", "available_page", "virtual",
         "available_virtual", "extended")
    ]


class BasicLimits(c.Structure):
    _fields_ = [
        ("process_time", c.c_longlong), ("job_time", c.c_longlong),
        ("flags", w.DWORD), ("min_ws", c.c_size_t), ("max_ws", c.c_size_t),
        ("process_count", w.DWORD), ("affinity", c.c_size_t),
        ("priority", w.DWORD), ("scheduling", w.DWORD),
    ]


class ExtendedLimits(c.Structure):
    _fields_ = [
        ("basic", BasicLimits), ("io_counters", c.c_uint64 * 6),
        ("process_limit", c.c_size_t), ("job_limit", c.c_size_t),
        ("peak_process", c.c_size_t), ("peak_job", c.c_size_t),
    ]


def win(dll, name, args, result):
    fn = getattr(dll, name)
    fn.argtypes = args
    fn.restype = result
    return fn


kernel = c.WinDLL("kernel32", use_last_error=True)
ntdll = c.WinDLL("ntdll")
create_job = win(kernel, "CreateJobObjectW", [c.c_void_p, w.LPCWSTR], w.HANDLE)
job_args = [w.HANDLE, c.c_int, c.c_void_p, w.DWORD]
set_job = win(kernel, "SetInformationJobObject", job_args, w.BOOL)
query_job = win(kernel, "QueryInformationJobObject",
                job_args + [c.c_void_p], w.BOOL)
assign_job = win(kernel, "AssignProcessToJobObject",
                 [w.HANDLE, w.HANDLE], w.BOOL)
close_handle = win(kernel, "CloseHandle", [w.HANDLE], w.BOOL)
terminate_job = win(kernel, "TerminateJobObject", [w.HANDLE, w.UINT], w.BOOL)
memory_status = win(kernel, "GlobalMemoryStatusEx",
                    [c.POINTER(MemoryStatus)], w.BOOL)
resume = win(ntdll, "NtResumeProcess", [w.HANDLE], c.c_long)


def assert_win(value):
    if not value:
        raise c.WinError(c.get_last_error())


def available_ram():
    info = MemoryStatus()
    info.size = c.sizeof(info)
    assert_win(memory_status(c.byref(info)))
    return info.available


def size(root):
    return sum(f.stat().st_size for f in root.rglob("*") if f.is_file())


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def write_json(path, value):
    with path.open("x", encoding="utf-8") as stream:
        json.dump(value, stream, indent=2)
        stream.write("\n")


def main():
    if len(sys.argv) != 2 or not sys.argv[1].replace("_", "").isalnum():
        raise SystemExit("Provide one new alphanumeric run ID with optional underscores.")
    budget = json.loads(BUDGET.read_text(encoding="utf-8"))
    if budget["review"]["decision"] != "approved":
        raise SystemExit("Pilot budget has no approval.")
    limits = budget["limits"]
    ram = limits["reserved_host_ram_bytes"]
    job_cap = limits["simulation_ram_budget_bytes"]
    disk = limits["disk_stop_free_bytes"]
    out_cap = limits["expected_max_run_output_bytes"]
    if limits["max_concurrent_jobs"] != 1:
        raise SystemExit("Only one concurrent pilot is supported.")
    before_ram = available_ram()
    before_disk = shutil.disk_usage(RUNS).free
    if before_ram < ram + job_cap or before_disk < disk + out_cap:
        raise SystemExit(f"NOT RUN: RAM available {before_ram}, disk free {before_disk}.")
    run = RUNS / sys.argv[1]
    run.mkdir()
    baseline = json.loads((ROOT / "verification/closure/rtl_manifest.json")
                          .read_text(encoding="utf-8"))
    inputs = {entry["path"]: sha(ROOT / entry["path"]) for entry in baseline["files"]}
    if any(inputs[f["path"]] != f["sha256"] for f in baseline["files"]):
        raise SystemExit("NOT RUN: source hashes differ from retained baseline.")
    baseline_spec = next((ROOT / "spec").glob("*v2.7.docx"))
    cmd = [
        sys.executable, "-B", str(ROOT / "sim/scripts/record_pilot_child.py"),
        str(run / "subprocesses.jsonl"), str(ROOT / "verification/scripts/run_sim.py"),
        "--rtl", "rtl", "--regs", "verification/env/regs_description.json",
        "--run-id", "cases", "--out-root", str(run),
        "--tests", ",".join(CASES), "--seeds", "1", "--timeout-s", "30",
    ]
    env = dict(os.environ)
    tool_bin = Path("C:/Tools/oss-cad-suite/bin")
    env["PATH"] = str(tool_bin) + os.pathsep + str(tool_bin.parent / "lib") + os.pathsep + env.get("PATH", "")
    env["PYTHONDONTWRITEBYTECODE"] = "1"
    scratch = run / "tmp"
    scratch.mkdir()
    env["TMP"] = env["TEMP"] = str(scratch)
    tool_hashes = {name: sha(Path(shutil.which(name, path=env["PATH"])))
                   for name in ("iverilog", "vvp")}
    write_json(run / "invocation.json", {
        "argv": cmd, "cwd": str(ROOT), "timeout_seconds": 120, "seed": 1,
        "configuration": {"cfg_default": {"dut": "m_legacy_gpio_wrap", "tests": list(CASES[:3])},
                          "cfg_async_csr": {"dut": "m_legacy_gpio_csr", "PARA_ASYNCHRONOUS": 1,
                                            "tests": [CASES[3]]}},
        "environment": {"PATH_prefix": [str(tool_bin), str(tool_bin.parent / "lib")],
                        "PYTHONDONTWRITEBYTECODE": "1", "TMP": str(scratch), "TEMP": str(scratch)},
        "budget_sha256": sha(BUDGET), "supervisor_sha256": sha(Path(__file__)),
        "python_version": sys.version, "tool_sha256": tool_hashes,
        "recorder_sha256": sha(ROOT / "sim/scripts/record_pilot_child.py"),
        "hds_sha256": sha(baseline_spec), "input_sha256": inputs,
        "retention_notes": "Existing harness, pilot only. No sealed cold-replay scope or closure receipts.",
    })
    handle = create_job(None, None)
    assert_win(handle)
    config = ExtendedLimits()
    config.basic.flags = 0x0200 | 0x2000  # JOB_MEMORY | KILL_ON_JOB_CLOSE
    config.job_limit = job_cap
    peak = None
    status = "tool_error"
    reason = ""
    rc = None
    min_ram = before_ram
    t0 = time.monotonic()
    try:
        assert_win(set_job(handle, 9, c.byref(config), c.sizeof(config)))
        with (run / "supervisor.log").open("xb") as log:
            child = subprocess.Popen(cmd, cwd=ROOT, env=env, stdout=log,
                                     stderr=subprocess.STDOUT, creationflags=0x00000004)
            try:
                assert_win(assign_job(handle, int(child._handle)))
                if resume(int(child._handle)) != 0:
                    raise RuntimeError("Unable to resume the process after assigning the job.")
                while child.poll() is None:
                    avail = available_ram()
                    min_ram = min(min_ram, avail)
                    if avail < ram:
                        reason = "host RAM reserve crossed"
                    elif shutil.disk_usage(RUNS).free < disk or size(run) >= out_cap:
                        reason = "disk guard crossed"
                    elif time.monotonic() - t0 >= 120:
                        reason = "whole-pilot timeout"
                    if reason:
                        assert_win(terminate_job(handle, 124))
                        status = "stopped"
                        break
                    time.sleep(0.05)
                rc = child.wait(timeout=15)
                if not reason:
                    status = "completed" if rc == 0 else "nonzero_exit"
            finally:
                if child.poll() is None:
                    child.kill()
                    child.wait(timeout=15)
                assert_win(query_job(handle, 9, c.byref(config), c.sizeof(config), None))
                peak = config.peak_job
    except (OSError, RuntimeError, subprocess.SubprocessError) as error:
        reason = str(error)
    finally:
        close_handle(handle)
        unchanged = all(sha(ROOT / f) == digest for f, digest in inputs.items())
        write_json(run / "resource_usage.json", {
            "run_id": run.name, "status": status, "reason": reason,
            "command_exit": rc, "seconds": round(time.monotonic() - t0, 3),
            "concurrent_jobs": 1, "peak_job_committed_bytes": peak,
            "peak_method": "Windows Job Object PeakJobMemoryUsed. Commit, not RSS.",
            "job_limit_bytes": job_cap, "ram_reserve_bytes": ram,
            "host_ram_available_before_bytes": before_ram,
            "host_ram_available_min_sampled_bytes": min_ram,
            "host_ram_available_after_bytes": available_ram(),
            "disk_free_before_bytes": before_disk, "disk_free_after_bytes": shutil.disk_usage(RUNS).free,
            "output_bytes_excluding_resource_record": size(run), "output_budget_bytes": out_cap,
            "waveform": {"status": "not_captured", "scope": [], "window": None,
                         "reason": "approved pilot without waveform"},
            "input_hashes_unchanged": unchanged,
        })
    print(f"{status}: rc={rc}, job peak={peak} bytes, run={run}, {reason}")
    return 0 if status == "completed" and unchanged else 1


if __name__ == "__main__":
    sys.exit(main())
