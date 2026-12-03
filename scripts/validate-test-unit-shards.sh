#!/usr/bin/env bash

set -euo pipefail

manifest=$1
repo_root=$(cd "$(dirname "$0")/.." && pwd)
expected=$(mktemp)
actual=$(mktemp)
actual_unique=$(mktemp)
trap 'rm -f "$expected" "$actual" "$actual_unique"' EXIT

while IFS= read -r go_mod; do
  module=${go_mod%/go.mod}
  [[ "$module" == "./tools/cosmovisor" ]] && continue
  (cd "$repo_root/$module" && go list ./...)
done < <(cd "$repo_root" && find . -type f -name go.mod | sort) | sort > "$expected"

while IFS='|' read -r shard module package_csv; do
  case "$shard" in
    '' | \#*) continue ;;
  esac
  if [[ ! "$shard" =~ ^0[0-3]$ || -z "$module" || -z "$package_csv" ]]; then
    echo "Invalid test-unit shard entry: $shard|$module|$package_csv" >&2
    exit 1
  fi
  if [[ ! -f "$repo_root/$module/go.mod" ]]; then
    echo "Test-unit shard module has no go.mod: $module" >&2
    exit 1
  fi

  packages=${package_csv//,/ }
  # package patterns are repository-controlled entries in the shard manifest.
  # shellcheck disable=SC2086
  (cd "$repo_root/$module" && go list $packages)
done < "$manifest" | sort > "$actual"

sort -u "$actual" > "$actual_unique"
duplicates=$(uniq -d "$actual")
if [[ -n "$duplicates" ]]; then
  echo "Packages assigned to multiple test-unit shard entries:" >&2
  echo "$duplicates" >&2
  exit 1
fi

if ! diff -u "$expected" "$actual_unique"; then
  echo "test-unit shard manifest does not cover every tested package exactly once" >&2
  exit 1
fi
