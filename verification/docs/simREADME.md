# Run outputs / Kết quả chạy

All simulation, mutation and formal run folders of the GPIO verification, kept as evidence (passing and failing). Written by the scripts of `../verification/scripts` and `../verification/formal`; see `../verification/README.md`.

- `runs/c00N_base/`: regression runs (one folder per test and seed, `results.json`); `c00N_mut_mutants/`, `c00N_mut_mutation_report.json`: mutation campaigns; `formal_*`: SymbiYosys runs; `ev_*`: evidence bundles with manifests; `c006_directed/`: directed tests.
- `mutants/`: RTL copies of each mutation campaign.
- Run folders created before 2026-11-23 record the old paths (`verification/sim/...`, `sim/...`) in their command files; their content is unchanged.
