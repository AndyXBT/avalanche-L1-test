#!/usr/bin/env bash
# Runs both test phases in one call.
# Expects the work directory used by the harness (hard-coded as /home/claude/work).
set -euo pipefail
W=/home/claude/work
for f in avalanchego-v1.15.4/avalanchego contracts.json l1harness.bin plugins-control plugins-skiptx plugins-skipboth; do
  [ -e "$W/$f" ] || { echo "missing: $W/$f (see README.md)"; exit 1; }
done
cd "$W"
for phase in access enforcement; do
  for r in 1 2; do
    mkdir -p "out/$phase-$r"
    OUT="$W/out/$phase-$r" ./l1harness.bin -phase "$phase" > "out/$phase-$r/$phase.log" 2>&1
    cp out/genesis.json "out/$phase-$r/" 2>/dev/null || true
    [ "$phase" = enforcement ] && bash extract.sh "out/$phase-$r/$phase.log" "out/$phase-$r"
  done
done
