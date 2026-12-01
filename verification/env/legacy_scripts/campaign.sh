#!/bin/sh
# Campaign driver (R-216): baseline regression with 5 seeds, then the mutation campaign against that baseline.
# Usage: sh campaign.sh <python> <run-id-prefix>   (run from the IP folder 024_GPIO; outputs in verification/sim/runs)
PY="$1"; ID="$2"
"$PY" verification/env/legacy_scripts/run_sim.py --rtl rtl --regs verification/env/regs_description.json --run-id "${ID}_base" --all --seeds 5 > "verification/sim/runs/${ID}_base.out" 2>&1
"$PY" verification/env/legacy_scripts/run_mutants.py --rtl rtl --regs verification/env/regs_description.json --run-id "${ID}_mut" --seeds 3 --baseline-results "verification/sim/runs/${ID}_base/results.json" > "verification/sim/runs/${ID}_mut.out" 2>&1
