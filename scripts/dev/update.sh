#!/usr/bin/env bash
# Refresh repository pins without building or deploying anything. Plain runs
# leave homelab-only flake inputs, homelab container digests, and custom
# packages pinned; --all moves those too. A failed step does not stop the rest.
set -euo pipefail

usage() {
  echo "usage: $0 [--all]" >&2
  exit 2
}

all=false
case $# in
  0) ;;
  1) if [[ $1 == --all ]]; then all=true; else usage; fi ;;
  *) usage ;;
esac

cd "$(dirname "${BASH_SOURCE[0]}")/../.."

# Root flake inputs consumed only by homelab modules.
homelab_inputs=(food-tracker-src homelab-mcp leerr portfolio-tracker)

steps=(flake-inputs flake-lock pi-config agent-plugins)
if $all; then steps+=(packages); fi
steps+=(t3code nvim-plugins)
if $all; then steps+=(containers); fi
steps+=(fish-plugins skills)

# Every root input except the homelab ones; a stale name fails loudly.
non_homelab_inputs() {
  jq -er '$ARGS.positional as $skip | .nodes.root.inputs | keys as $inputs
    | ($skip - $inputs) as $unknown
    | if $unknown != [] then error("homelab inputs missing from flake.lock: \($unknown | join(" "))")
      else ($inputs - $skip)[] end' flake.lock --args "${homelab_inputs[@]}"
}

run_step() {
  case $1 in
    flake-inputs)
      if $all; then
        python3 scripts/dev/update-source-pins.py flake-inputs
      else
        python3 scripts/dev/update-source-pins.py flake-inputs "${homelab_inputs[@]/#/--skip=}"
      fi
      ;;
    flake-lock)
      if $all; then
        nix flake update
      else
        local inputs
        inputs=$(non_homelab_inputs) || return
        mapfile -t inputs <<<"$inputs"
        nix flake update "${inputs[@]}"
      fi
      ;;
    pi-config) bash packages/update-pi-config.sh ;;
    agent-plugins) python3 scripts/dev/update-source-pins.py agent-plugins ;;
    packages) PACKAGES='' scripts/ci/update-packages.sh --local ;;
    t3code) python3 packages/update-t3code.py ;;
    nvim-plugins) scripts/dev/nvim-plugin-pins.sh --all ;;
    containers)
      nix shell --inputs-from . nixpkgs#skopeo --command \
        python3 scripts/dev/update-source-pins.py containers
      ;;
    fish-plugins) python3 scripts/dev/update-source-pins.py fish-plugins ;;
    skills)
      nix shell --inputs-from . nixpkgs#npins --command \
        npins --lock-file modules/agent-tools/npins/sources.json update
      ;;
  esac
}

failed=()
for step in "${steps[@]}"; do
  echo "=== $step ==="
  run_step "$step" || failed+=("$step")
done

if ((${#failed[@]})); then
  echo "Update incomplete. Failed steps: ${failed[*]}" >&2
  echo "Successful updates remain in the worktree. Review the diff and rerun before building." >&2
  exit 1
fi

if $all; then
  echo "All pins refreshed."
else
  echo "Pins refreshed; homelab inputs, container images, and custom packages were left alone ('make update-all' moves them)."
fi
system=$(nix eval --impure --raw --expr builtins.currentSystem 2>/dev/null) || system='<system>'
echo "Nothing was deployed. Review the diff, then check the editor and build before 'make rebuild':"
echo "  nix build .#checks.$system.nvim .#checks.$system.hjem-lifecycle-regression --no-link"
