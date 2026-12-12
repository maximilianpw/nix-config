#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/waybar"
# Waybar 0.16 owns the IPC connection and dispatches Lua natively. An
# integer count would shift the IDs by nine on the second monitor.
jq -e '.["modules-left"] | map(select(contains("workspace"))) == ["hyprland/workspaces"]' config.jsonc >/dev/null
grep -v '^[[:space:]]*//' modules.jsonc | jq -e '
  .["hyprland/workspaces"] |
  .["persistent-workspaces"]["*"] == [range(1;10)] and
  .["all-outputs"] and .format == "{id}" and (has("on-click") | not)
' >/dev/null

echo 'native workspace button tests passed'
