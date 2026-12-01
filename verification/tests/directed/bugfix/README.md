# GPIO defect fixes BUG-001..004: tests

Run from the folder `024_GPIO` (Icarus Verilog on PATH). Written against the RTL after the DMA step (baseline snapshot no longer kept).

    python verification/scripts/run_directed.py --suite bugfix --run-id <id>      # current RTL; outputs in sim/runs/<id>/

The baseline snapshots used when these tests were written (before/after matrix of the change step) no longer exist (folder reorganization of 2026-11-23); the tests now run on the current RTL only, where every test must pass.

- `feature_osc_reset_no_false_event`, `feature_osc_reset_level_mode`: BUG-002 (OSC-only reset).
- `feature_sync_en_default`: BUG-003 (GPIO_CTL reset 0xFF, synchronized default).
- `feature_async_csr`: BUG-001 (asynchronous CSR elaborates and works with the shipped synchronizer).
- BUG-004 is a specification text change (no RTL, no test).
- Basic tests (also reused from `../dma_gpio_to_mem`) pass before and after. Testbenches are self-contained.
