#!/usr/bin/env bash
# Run one evaluation: listing x model x run_n. Skips if the result already
# exists (resume). Retries on rate limit. Writes results/raw/{id}_{model}_{n}.json
# atomically (tmp + mv).
#
# Usage: run-one.sh <listing_id> <model> <run_n>
set -euo pipefail

LID="$1"; MODEL="$2"; N="$3"
BENCH="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RAW="$BENCH/results/raw"
mkdir -p "$RAW"
SAFE_MODEL="${MODEL//[^a-zA-Z0-9._-]/-}"
OUT="$RAW/${LID}_${SAFE_MODEL}_${N}.json"

if [ -s "$OUT" ] && python3 -c "import json;json.load(open('$OUT'))" 2>/dev/null; then
  echo "skip $LID $MODEL #$N (done)"
  exit 0
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
USER_TURN="$(node "$BENCH/runner/compose-prompt.mjs" "$BENCH/data/listings/$LID.txt" "$WORK/sys.txt")"

for attempt in 1 2 3 4 5; do
  set +e
  RESP="$(claude -p "$USER_TURN" \
    --system-prompt-file "$WORK/sys.txt" \
    --model "$MODEL" \
    --output-format json \
    --tools "" \
    --setting-sources "" 2>"$WORK/stderr.log")"
  RC=$?
  set -e
  if [ $RC -eq 0 ] && [ -n "$RESP" ]; then
    printf '%s' "$RESP" > "$WORK/out.json"
    if python3 - "$WORK/out.json" <<'EOF'
import json,sys
d=json.load(open(sys.argv[1]))
sys.exit(0 if not d.get('is_error') and d.get('result') else 1)
EOF
    then
      mv "$WORK/out.json" "$OUT"
      echo "done $LID $MODEL #$N"
      exit 0
    fi
  fi
  ERR="$(cat "$WORK/stderr.log" 2>/dev/null | tail -c 300)"
  echo "fail $LID $MODEL #$N attempt $attempt rc=$RC: $ERR" >&2
  if echo "$ERR$RESP" | grep -qiE "rate.?limit|overloaded|529|usage limit"; then
    sleep $((attempt * 600))
  else
    sleep $((attempt * 20))
  fi
done
echo "GIVEUP $LID $MODEL #$N" >&2
exit 1
