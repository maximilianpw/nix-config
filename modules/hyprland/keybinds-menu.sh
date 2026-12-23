#!/usr/bin/env bash
set -euo pipefail

# Hyprland modmask bits: SHIFT 1, CTRL 4, ALT 8, SUPER 64. All four together is
# the keyd hyper key (Caps Lock held).
rows() {
  hyprctl -j binds | jq -r '
  def bit($n): ((. / $n) | floor) % 2 == 1;
  def mods:
    if . == 77 then "HYPER"
    else [
      (if bit(64) then "SUPER" else empty end),
      (if bit(4) then "CTRL" else empty end),
      (if bit(8) then "ALT" else empty end),
      (if bit(1) then "SHIFT" else empty end)
    ] | join(" + ")
    end;
  def key:
    {"mouse:272": "Left drag", "mouse:273": "Right drag", "mouse_down": "Scroll down", "mouse_up": "Scroll up"}[.] // .;
  .[]
  | select(.has_description)
  | (.modmask | mods) as $mods
  | (.key | key) as $key
  | (if .submap == "" then "" else "[\(.submap)] " end)
    + (if $mods == "" then $key else "\($mods) + \($key)" end)
    + "  —  \(.description)"
'
}

if [[ ${1:-} == --list ]]; then
  rows
  exit
fi
rows | vicinae dmenu --navigation-title Keybindings --placeholder "Search keybindings" --no-quick-look >/dev/null || true
