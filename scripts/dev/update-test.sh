#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/repo/scripts/dev" "$tmp/repo/scripts/ci" "$tmp/repo/packages"
repo=$tmp/repo
cp "$repo_root/Makefile" "$repo_root/scripts/dev/update.sh" "$repo/"
mv "$repo/update.sh" "$repo/scripts/dev/update.sh"
printf '%s\n' '{"nodes":{"root":{"inputs":{"homelab-mcp":"a","leerr":"b","nixpkgs":"c","food-tracker-src":"d","portfolio-tracker":"e","rex":"f"}}}}' >"$repo/flake.lock"

# Each stub records its step and fails when named in TEST_FAILURES.
record='printf "%s\n" "$step" >>"$TEST_CALLS"; case " ${TEST_FAILURES:-} " in *" ${step%% *} "*) exit 1 ;; esac'
stub() {
  printf '#!/bin/sh\n%s\n%s\n' "$2" "$record" >"$1"
  chmod +x "$1"
}
stub "$repo/scripts/dev/update-source-pins.py" 'step="$*"'
stub "$repo/packages/update-t3code.py" 'step=t3code; [ $# = 0 ] || exit 99'
stub "$repo/packages/update-pi-config.sh" 'step=pi-config'
stub "$repo/scripts/ci/update-packages.sh" 'step=packages; [ "$*" = --local ] && [ -z "${PACKAGES:-}" ] || exit 99'
stub "$repo/scripts/dev/nvim-plugin-pins.sh" 'step=nvim-plugins; [ "$*" = --all ] || exit 99'
stub "$repo/scripts/dev/with-github-auth.sh" 'exec "$@"'
# Run the stubbed Python files as scripts, like the real interpreter would.
stub "$tmp/bin/python3" 'exec "$@"'
stub "$tmp/bin/nix" '
case "$*" in
  "flake update"*) shift 2; step="flake-lock $*" ;;
  "shell --inputs-from . nixpkgs#skopeo --command python3 "*) shift 5; exec "$@" ;;
  "shell --inputs-from . nixpkgs#npins --command npins --lock-file modules/agent-tools/npins/sources.json update") step=skills ;;
  "eval --impure --raw --expr builtins.currentSystem") printf test-system; exit 0 ;;
  *) echo "unexpected nix command: $*" >&2; exit 99 ;;
esac'

export PATH="$tmp/bin:$PATH" TEST_CALLS="$tmp/calls" PACKAGES=must-not-narrow
all_steps=(flake-inputs 'flake-lock ' pi-config agent-plugins packages t3code nvim-plugins containers fish-plugins skills)
update_steps=('flake-inputs --skip=food-tracker-src --skip=homelab-mcp --skip=leerr --skip=portfolio-tracker' 'flake-lock nixpkgs rex' pi-config agent-plugins t3code nvim-plugins fish-plugins skills)

expect_run() {
  local target=$1 failures=$2
  shift 2
  : >"$TEST_CALLS"
  if [[ -z $failures ]]; then
    TEST_FAILURES='' make -C "$repo" "$target" >"$tmp/out" 2>"$tmp/err"
    grep -Fq 'Nothing was deployed.' "$tmp/out"
    grep -Fq '.#checks.test-system.nvim' "$tmp/out"
  elif TEST_FAILURES=$failures make -C "$repo" "$target" >"$tmp/out" 2>"$tmp/err"; then
    echo "make $target passed with failed steps: $failures" >&2
    exit 1
  else
    grep -Fq "Failed steps: $failures" "$tmp/err"
    ! grep -Fq 'Nothing was deployed.' "$tmp/out"
  fi
  diff -u <(printf '%s\n' "$@") "$TEST_CALLS"
}

expect_run update-all '' "${all_steps[@]}"
grep -Fq 'All pins refreshed.' "$tmp/out"
for failure in flake-inputs flake-lock pi-config agent-plugins packages t3code nvim-plugins containers fish-plugins skills 'packages containers'; do
  expect_run update-all "$failure" "${all_steps[@]}"
done

# make update leaves homelab-only inputs, container images, and packages pinned.
expect_run update '' "${update_steps[@]}"
grep -Fq "homelab inputs, container images, and custom packages were left alone" "$tmp/out"
expect_run update agent-plugins "${update_steps[@]}"

# A homelab input missing from the lock fails that step instead of updating it.
printf '%s\n' '{"nodes":{"root":{"inputs":{"leerr":"b","nixpkgs":"c"}}}}' >"$repo/flake.lock"
expect_run update flake-lock "${update_steps[0]}" pi-config agent-plugins t3code nvim-plugins fish-plugins skills
grep -Fq 'homelab inputs missing from flake.lock: food-tracker-src homelab-mcp portfolio-tracker' "$tmp/err"

if "$repo/scripts/dev/update.sh" --bogus 2>/dev/null; then
  echo "update.sh accepted an unknown argument" >&2
  exit 1
fi

echo 'update orchestration tests passed'
