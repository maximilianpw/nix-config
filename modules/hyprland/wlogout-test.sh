#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

# Waybar's service kills its remaining children when hyprshutdown closes
# the bar. The helper and its post-exit command must share a separate scope.
jq -e -f /dev/stdin session-actions.json >/dev/null <<'JQ'
  INDEX(.label) | map_values(.action) |
  ([.logout, .reboot, .shutdown] | all(startswith("systemd-run --user --scope hyprshutdown "))) and
  (.shutdown | endswith("-p 'systemctl poweroff'")) and
  (.reboot | endswith("-p 'systemctl reboot'")) and
  .hibernate == "systemctl hibernate" and
  .suspend == "systemctl suspend"
JQ

echo 'wlogout power menu tests passed'
