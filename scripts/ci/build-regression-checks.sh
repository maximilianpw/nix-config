#!/usr/bin/env bash

set -euo pipefail

if (( $# > 1 )) || [[ $# == 1 && $1 != --serial ]]; then
  echo "usage: $0 [--serial]" >&2
  exit 2
fi

# The flake owns registration. Do not include eval-* host builds or the
# separately scheduled lint check, and do not hide evaluation failures in a
# process substitution feeding the read loop.
names=$(nix eval --raw .#checks.x86_64-linux --apply \
  'checks: builtins.concatStringsSep "\n" (builtins.filter (name: builtins.match ".*-regression" name != null) (builtins.attrNames checks))')
if [[ -z $names ]]; then
  echo "No x86_64-linux regression checks are registered" >&2
  exit 1
fi

checks=()
while IFS= read -r name; do
  checks+=(".#checks.x86_64-linux.$name")
done <<< "$names"

if [[ ${1:-} == --serial ]]; then
  # Separate evaluators release each host's configuration between checks.
  for check in "${checks[@]}"; do
    echo "Building $check"
    nix build --no-link "$check"
  done
else
  nix build --no-link "${checks[@]}"
fi
