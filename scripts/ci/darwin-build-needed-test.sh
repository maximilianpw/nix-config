#!/usr/bin/env bash
set -euo pipefail

script=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/darwin-build-needed.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
git config user.email test@example.invalid
git config user.name test
git commit -q --allow-empty -m base
base=$(git rev-parse HEAD)

# expect RESULT PATH...: commit PATHs on a fresh branch from base, then check.
expect() {
  local want=$1
  shift
  git checkout -q --detach "$base"
  for path in "$@"; do
    mkdir -p "$(dirname "$path")"
    echo "$RANDOM" > "$path"
  done
  git add -A
  git commit -q -m change
  local got
  got=$(bash "$script" "$base")
  if [[ $got != "$want" ]]; then
    echo "FAIL: $* -> $got, expected $want" >&2
    exit 1
  fi
}

expect false README.md
expect false docs/homelab-recovery.md homelab/immich.nix machines/kim.nix
expect false machines/harry.nix machines/hardware/harry-disko.nix
expect false machines/hardware/kim.nix scripts/rebuild/nixos-build.sh
expect false .github/workflows/update-packages.yml
expect true flake.lock
expect true packages/pi-config.nix
expect true homelab/inventory/services.nix
expect true machines/joyce.nix
expect true users/maxpw/files/editable/agents/shared/AGENTS.md
expect true .github/workflows/ci.yml
expect true README.md modules/home/darwin-apps.nix
expect true some-new-directory/default.nix

[[ $(bash "$script" "") == true ]]
[[ $(bash "$script" 0000000000000000000000000000000000000000) == true ]]

echo "darwin-build-needed: ok"
