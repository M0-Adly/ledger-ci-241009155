#!/usr/bin/env bash
set -uo pipefail

failures=0

check_structure() {
  local dir
  for dir in "batches" "scripts" "tests/sample_batches"; do
    if [[ ! -d "$dir" ]]; then
      echo "[FAIL] Missing required directory: $dir" >&2
      ((failures += 1))
    fi
  done

  if [[ ! -f "tests/expected_output.txt" ]]; then
    echo "[FAIL] Missing required file: tests/expected_output.txt" >&2
    ((failures += 1))
  fi
}

check_scripts() {
  local script first_line
  shopt -s nullglob
  local script_files=(scripts/*.sh)
  shopt -u nullglob

  if (( ${#script_files[@]} == 0 )); then
    echo "[FAIL] No scripts/*.sh files found" >&2
    ((failures += 1))
    return
  fi

  for script in "${script_files[@]}"; do
    IFS= read -r first_line < "$script" || first_line=""
    if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
      echo "[FAIL] Invalid shebang in $script: $first_line" >&2
      ((failures += 1))
    fi

    if [[ ! -x "$script" ]]; then
      echo "[FAIL] Script not executable: $script" >&2
      ((failures += 1))
    fi

    if ! bash -n "$script" 2>/dev/null; then
      echo "[FAIL] Syntax error in $script" >&2
      ((failures += 1))
    fi
  done
}

check_secrets() {
  if grep -rnE --exclude="check_ledger.sh" '(CARD_NUMBER|CVV|SECRET_KEY)=' batches/ scripts/ >/dev/null 2>&1; then
    echo "[FAIL] Potential secret pattern found in batches/ or scripts/" >&2
    grep -rnE --exclude="check_ledger.sh" '(CARD_NUMBER|CVV|SECRET_KEY)=' batches/ scripts/ >&2 || true
    ((failures += 1))
  fi
}

check_batches() {
  local batch_file line_num tx_id category status amount extra
  shopt -s nullglob
  local batch_files=(batches/*.csv)
  shopt -u nullglob

  if (( ${#batch_files[@]} == 0 )); then
    echo "[FAIL] No CSV files found in batches/" >&2
    ((failures += 1))
    return
  fi

  for batch_file in "${batch_files[@]}"; do
    if [[ ! -s "$batch_file" ]]; then
      echo "[FAIL] Batch file is empty: $batch_file" >&2
      ((failures += 1))
      continue
    fi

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

check_functional_test() {
  if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    echo "[FAIL] Functional test diff failed against tests/expected_output.txt" >&2
    ((failures += 1))
  fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
