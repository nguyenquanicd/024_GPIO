import json
from pathlib import Path
import runpy
import subprocess
import sys


def main():
    receipt = Path(sys.argv[1])
    sys.argv = sys.argv[2:]
    run_original = subprocess.run

    def record(event):
        with receipt.open("a", encoding="utf-8") as stream:
            stream.write(json.dumps(event) + "\n")

    def run_recorded(argv, *args, **kwargs):
        if Path(argv[0]).stem.lower() == "iverilog":
            argv = [argv[0], "-v", *argv[1:]]
        record({"event": "launch", "argv": list(argv), "cwd": str(Path.cwd())})
        try:
            result = run_original(argv, *args, **kwargs)
        except (OSError, subprocess.SubprocessError) as error:
            record({"event": "error", "type": type(error).__name__, "detail": str(error)})
            raise
        record({"event": "exit", "returncode": result.returncode,
                "windows_exit_hex": f"0x{result.returncode & 0xffffffff:08X}"})
        return result

    subprocess.run = run_recorded
    runpy.run_path(sys.argv[0], run_name="__main__")


if __name__ == "__main__":
    main()
