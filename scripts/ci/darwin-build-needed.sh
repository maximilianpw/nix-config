#!/usr/bin/env bash
# Prints true when the changes since BASE may change what joyce builds, so CI
# runs the slow macOS build only then. A missing or unknown BASE (a new
# branch, a force push) prints true.
set -euo pipefail

base=${1:-}
if [[ -z $base ]] || ! git cat-file -e "$base^{commit}" 2>/dev/null; then
  echo true
  exit 0
fi

# Paths joyce's evaluation never reads. Everything else, including new
# top-level paths, counts: a wasted build is cheaper than a missed break.
skip='^(docs/|scripts/|homelab/|machines/(kim|harry|cuno)\.nix$|machines/hardware/|[^/]+\.md$|\.github/workflows/update-|\.github/dependabot)'
# lib/mksystem.nix passes the homelab inventory to every host's modules.
keep='^homelab/inventory/'

while IFS= read -r path; do
  if [[ $path =~ $keep ]] || ! [[ $path =~ $skip ]]; then
    echo true
    exit 0
  fi
done < <(git diff --name-only "$base" HEAD)

echo false
