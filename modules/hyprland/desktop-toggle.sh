#!/usr/bin/env bash
set -euo pipefail

: "${DESKTOP_SHELL:?DESKTOP_SHELL must be set}"
: "${NIGHTLIGHT_TEMPERATURE:?NIGHTLIGHT_TEMPERATURE must be set}"

# hyprsunset's identity temperature; anything warmer means the filter is on.
IDENTITY_TEMPERATURE=6000
NIGHTLIGHT_SIGNAL=10
IDLE_SIGNAL=11

usage() {
  echo "usage: desktop-toggle {nightlight|idle} [toggle|status]" >&2
  exit 2
}

feature="${1:-}"
action="${2:-toggle}"
[[ $action == toggle || $action == status ]] || usage

refresh_bar() {
  if [[ $DESKTOP_SHELL == quickshell ]]; then
    qs ipc -c desktop call bar refresh "$feature" >/dev/null 2>&1 || true
  elif [[ $DESKTOP_SHELL == noctalia ]]; then
    noctalia msg plugin "maxpw/desktop:$feature" all refresh >/dev/null 2>&1 || true
  else
    systemctl --user kill --kill-whom=main --signal="RTMIN+$1" waybar.service 2>/dev/null || true
  fi
}

announce() {
  notify-send --app-name=Desktop --hint=string:x-canonical-private-synchronous:desktop-toggle "$1"
}

nightlight_temperature() {
  local output
  output="$(hyprctl hyprsunset temperature 2>/dev/null)" || return 0
  [[ $output =~ [0-9]+ ]] && printf '%s' "${BASH_REMATCH[0]}"
}

nightlight() {
  local temperature
  temperature="$(nightlight_temperature)"
  local on=false
  [[ -n $temperature ]] && ((temperature < IDENTITY_TEMPERATURE)) && on=true

  if [[ $action == status ]]; then
    if [[ -z $temperature ]]; then
      printf '{"text":"󰖙","class":"unavailable","tooltip":"hyprsunset is not running"}\n'
    elif $on; then
      printf '{"text":"󰖔","class":"on","tooltip":"Night light on (%sK)"}\n' "$temperature"
    else
      printf '{"text":"󰖙","class":"off","tooltip":"Night light off"}\n'
    fi
    return
  fi

  if $on; then
    hyprctl hyprsunset identity >/dev/null
    announce "Night light off"
  else
    hyprctl hyprsunset temperature "$NIGHTLIGHT_TEMPERATURE" >/dev/null
    announce "Night light on"
  fi
  refresh_bar "$NIGHTLIGHT_SIGNAL"
}

# Holding a systemd idle inhibitor, rather than stopping hypridle, keeps its
# lock-before-suspend working while the idle timers are paused.
idle() {
  local awake=false
  systemctl --user --quiet is-active stay-awake.service && awake=true

  if [[ $action == status ]]; then
    if $awake; then
      printf '{"text":"󰈈","class":"awake","tooltip":"Staying awake: idle lock paused (up to 2h)"}\n'
    else
      printf '{"text":"󰈉","class":"idle","tooltip":"Idle lock on"}\n'
    fi
    return
  fi

  if $awake; then
    systemctl --user stop stay-awake.service
    announce "Idle lock on"
  else
    systemd-run --user --quiet --unit=stay-awake --description="Stay awake" \
      --collect --property=PartOf=graphical-session.target \
      systemd-inhibit --what=idle --who=desktop-toggle --why="Stay awake" sleep 2h
    announce "Staying awake: idle lock paused for 2h"
  fi
  refresh_bar "$IDLE_SIGNAL"
}

case "$feature" in
  nightlight) nightlight ;;
  idle) idle ;;
  *) usage ;;
esac
