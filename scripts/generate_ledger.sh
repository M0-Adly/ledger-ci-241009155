#!/usr/bin/env bash
set -euo pipefail

target_dir="${1:-batches}"
maintainer_id="241009155"
high_value_limit=750

if [[ ! -d "$target_dir" ]]; then
  echo "Error: Target directory '$target_dir' does not exist." >&2
  exit 1
fi

shopt -s nullglob
csv_files=("$target_dir"/*.csv)
shopt -u nullglob

if (( ${#csv_files[@]} == 0 )); then
  echo "Error: No .csv files found in '$target_dir'." >&2
  exit 1
fi

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

declare -A cat_tx=()
declare -A cat_approved=()
declare -A cat_issues=()

for filepath in "${csv_files[@]}"; do
  while IFS=, read -r tx_id category status amount; do
    [[ -z "$tx_id" ]] && continue
    ((total_tx += 1))
    ((cat_tx["$category"] += 1))

    if [[ "$status" == "APPROVED" ]]; then
      ((approved_volume += amount))
      ((cat_approved["$category"] += amount))
    elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
      ((total_issues += 1))
      ((cat_issues["$category"] += 1))
    fi

    if (( amount > high_value_limit )); then
      ((high_value_tx += 1))
    fi
  done < "$filepath"
done

printf "# Payment Ledger Audit Report\n"
printf -- "-Maintainer ID: %s\n" "$maintainer_id"
printf -- "-Total Transactions: %d\n" "$total_tx"
printf -- "-Approved Volume: \$%d\n" "$approved_volume"
printf -- "-Flagged or Declined: %d\n" "$total_issues"
printf -- "-High-Value Transactions (>%d): %d\n\n" "$high_value_limit" "$high_value_tx"
printf "## Breakdown by Category\n"

for category in "${!cat_tx[@]}"; do
  tx_count="${cat_tx[$category]:-0}"
  approved_amt="${cat_approved[$category]:-0}"
  issue_count="${cat_issues[$category]:-0}"

  if (( issue_count > 0 )); then
    flag_label="[REVIEW]"
  else
    flag_label="[CLEAR]"
  fi

  printf -- "-%s: %d transactions (\$%d approved, %d issues) %s\n" \
    "$category" "$tx_count" "$approved_amt" "$issue_count" "$flag_label"
done | sort
