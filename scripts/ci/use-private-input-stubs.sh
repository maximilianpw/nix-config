#!/usr/bin/env bash

set -euo pipefail

# CI cannot fetch the private homelab-mcp and food-tracker-src inputs, and must
# not fetch the proprietary rex input. Relock the CI checkout onto the public
# stubs before any other nix command. The rewritten flake.lock is CI-local and must never be committed.
nix flake lock \
  --override-input homelab-mcp path:./tests/stubs/homelab-mcp \
  --override-input rex path:./tests/stubs/rex \
  --override-input food-tracker-src path:./tests/stubs/food-tracker
