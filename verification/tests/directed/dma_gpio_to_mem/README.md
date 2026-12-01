# GPIO pixel capture + DMA request: tests

Run from the folder `024_GPIO` (Icarus Verilog on PATH):

    python verification/scripts/run_directed.py --suite dma_gpio_to_mem --run-id <id>      # current RTL; outputs in sim/runs/<id>/

The baseline snapshots used when these tests were written (before/after matrix of the change step) no longer exist (folder reorganization of 2026-11-23); the tests now run on the current RTL only, where every test must pass.

- `tb_basic_*`: existing behavior; pass on the baseline and on the modified RTL (new ports left unconnected).
- `tb_feature_*`: new capture function (`-DHAS_CAP` connects the new ports); fail on the baseline (compile error: ports do not exist), pass on the modified RTL.
- Every testbench is self-contained (the common camera/DMA/APB part is repeated in each file, because Icarus resolves `include` from the working directory).
- Expected values come from the change request (report section 8), not from the RTL. Each testbench prints `TB_RESULT: PASS|FAIL <name>`.
