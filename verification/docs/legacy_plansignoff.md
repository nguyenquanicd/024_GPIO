# Gate records

| Gate | Date | Approver | Decision | Evidence bundle | Condition |
|---|---|---|---|---|---|
| G0 plan approved | 2026-11-21 | the user of the session (name not supplied) | approved with the targets and answers as proposed | `vplan.csv` check PASS, `verification_plan.md` | targets of section 9 and questions Q-004..Q-008 |
| G1 architecture | not started | | | | |
| G3 block plan and model | not started | | | | |
| G5 coverage closure | not started | | | | |
| G6 sign-off | not started | | | | |

An AI model never signs a gate (R-230).

## Decisions recorded before G0 (2026-11-21, user)

| ID | Decision |
|---|---|
| Q-001 | Scope = whole IP, two configurations (cfg_default, cfg_async_csr) |
| Q-002 | Coverage = functional (TB counters) + mutation; code coverage not measured |
| Q-003 | Counter clear and an edge in the same cycle: the increment wins (the specification: new value = old + 1, the clear is lost; an earlier reading "count restarts at 1" was wrong, see findings F-003) |
| Q-009 | Method = formal (Yosys/SymbiYosys/Z3) + simulation |
