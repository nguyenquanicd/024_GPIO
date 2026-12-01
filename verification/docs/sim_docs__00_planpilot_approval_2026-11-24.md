# GPIO v2.6 pilot approval

Date 2026-11-24. Approver is the project user in this conversation. Decision recorded from the user's approval of G1, the pilot and option A.

- G1 approves the topology and scope of [requalification_2026-11-24.md](requalification_2026-11-24.md), including the local models and both existing DUT configurations.
- Pilot budget is [resource_budget.json](../../env/resource_budget.json). One Windows Job Object caps aggregate process-tree commit at 128 MiB. Keep 1 GiB available on the host, a 2 GiB disk floor and a 64 MiB pilot output guard. No default waveform.
- Q-NEW-01 decision A. FULL is evaluated at the start of the capture-commit edge. If queue [A,B,C,D] is full and DMA acknowledges A on the same edge as capture commit E, pop A, discard E, set OVR and retain [B,C,D]. Apply this to the candidate follow-up oracle.
- This approval covers an existing-harness pilot. G3 model/coverage and formal resource admission, G5 closure and G6 sign-off remain open.

The current pilot uses one seed of the three existing combined tests and one standalone asynchronous CSR smoke test. The four cases are listed in run_bounded_pilot.py. A direct full-at-pop collision check requires a follow-up test and remains open.
