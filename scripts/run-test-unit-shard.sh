#!/usr/bin/env bash

set -uo pipefail

shard=$1
manifest=$2
shift 2

repo_root=$(cd "$(dirname "$0")/.." && pwd)
finalec=0
matched=0

while IFS='|' read -r entry_shard module package_csv; do
  case "$entry_shard" in
    '' | \#*) continue ;;
  esac
  [[ "$entry_shard" == "$shard" ]] || continue

  matched=1
  packages=${package_csv//,/ }
  cd "$repo_root/$module" || exit 1
  echo "Running unit tests for $(grep '^module' go.mod)"

  if command -v tparse > /dev/null 2>&1; then
    # package patterns are repository-controlled entries in the shard manifest.
    # shellcheck disable=SC2086
    go test -mod=readonly -json "$@" $packages | tparse
  else
    # shellcheck disable=SC2086
    go test -mod=readonly "$@" $packages
  fi
  ec=$?
  if [[ "$ec" -ne 0 ]]; then
    finalec=$ec
  fi
done < "$manifest"

if [[ "$matched" -eq 0 ]]; then
  echo "No test-unit entries found for shard $shard" >&2
  exit 1
fi

exit "$finalec"
