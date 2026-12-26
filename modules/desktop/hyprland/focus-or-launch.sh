#!/usr/bin/env bash
set -euo pipefail

: "${FOCUS_OR_LAUNCH_JQ:?FOCUS_OR_LAUNCH_JQ must be set}"

class="${1:?usage: focus-or-launch <window-class> <command> [args...]}"
shift

# Separate IPC query from matching and require exactly one JSON array so
# compositor, empty-response, or parse errors propagate instead of spawning a
# duplicate application instance.
clients_json="$(hyprctl clients -j)"
address="$(
  "$FOCUS_OR_LAUNCH_JQ" -sr --arg class "$class" '
    if length != 1 or (.[0] | type != "array") then
      error("expected a single JSON array from hyprctl clients -j")
    else
      first(
        .[0][]
        | select(((.class // "") | ascii_downcase) == ($class | ascii_downcase))
        | .address // empty
      ) // empty
    end
  ' <<<"$clients_json"
)"

if [[ -n "$address" ]]; then
  window_selector="$("$FOCUS_OR_LAUNCH_JQ" -rn --arg addr "$address" '("address:" + $addr) | @json')"
  hyprctl eval "hl.dispatch(hl.dsp.focus({ window = $window_selector }))"
else
  exec "$@"
fi
