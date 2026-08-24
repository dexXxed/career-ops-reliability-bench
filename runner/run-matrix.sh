#!/usr/bin/env bash
# Full bench matrix, resumable (run-one.sh skips completed cells):
#   repeatability: canonical listing x 10 runs x each model
#   drift:         every listing x 1 run x each model
# Usage: run-matrix.sh [parallelism]   (default 3)
set -euo pipefail

BENCH="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PAR="${1:-3}"
MODELS=("claude-sonnet-5" "claude-haiku-4-5-20251001")
# Two canonical listings: H10 (a messy multi-role HN post) and P25 (single role,
# structured ATS, mean score sitting on the 4.0 line). Repeatability measured on
# one listing cannot be told apart from a property of that listing.
CANONICAL=("H10" "P25")
REPEATS=10

TASKS="$(mktemp)"
for M in "${MODELS[@]}"; do
  for f in "$BENCH"/data/listings/*.txt; do
    LID="$(basename "$f" .txt)"
    if [[ " ${CANONICAL[*]} " == *" $LID "* ]]; then
      for n in $(seq 1 $REPEATS); do echo "$LID $M $n"; done
    else
      echo "$LID $M 1"
    fi
  done
done > "$TASKS"

echo "$(wc -l < "$TASKS" | tr -d ' ') cells, parallelism $PAR"
xargs -P "$PAR" -n 3 "$BENCH/runner/run-one.sh" < "$TASKS"
rm -f "$TASKS"
echo "matrix complete: $(ls "$BENCH/results/raw" | wc -l | tr -d ' ') results"
