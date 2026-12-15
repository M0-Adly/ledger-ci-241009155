#!/usr/bin/env bash
set -uo pipefail

failures=0

check_batches() {
  local batch_file line_num tx_id category status amount extra
  for batch_file in batches/*.csv; do
    line_num=0
    while IFS=, read -r tx_id category status amount extra || [[ -n "${tx_id:-}${category:-}${status:-}${amount:-}${extra:-}" ]]; do
      ((line_num += 1))
      if [[ -z "${tx_id:-}" || -z "${category:-}" || -n "${extra:-}" ]]; then
        echo "[FAIL] Invalid column count in $batch_file at line $line_num" >&2
        ((failures += 1))
        continue
      fi
      if [[ ! "${status:-}" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        echo "[FAIL] Invalid STATUS '${status:-}' in $batch_file at line $line_num" >&2
        ((failures += 1))
      fi
      if [[ ! "${amount:-}" =~ ^[0-9]+$ ]]; then
        echo "[FAIL] Invalid AMOUNT '${amount:-}' in $batch_file at line $line_num" >&2
        ((failures += 1))
      fi
    done < "$batch_file"
  done
}

check_batches
if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
