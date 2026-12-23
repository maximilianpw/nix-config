#!/usr/bin/env bash
set -euo pipefail

workspace=${1:?workspace path required}
appearance=${2:?appearance JSON required}
umask 077
mkdir -p "$(dirname "$workspace")"

# Use Rune's own write lock and atomic replacement protocol.
exec 9>>"$workspace.lock"
flock -w 5 9
if [[ -L $workspace ]]; then
  echo "Refusing to replace a symlink: $workspace" >&2
  exit 1
fi

tmp=$(mktemp "$workspace.XXXXXXXX")
trap 'rm -f "$tmp"' EXIT
if [[ -e $workspace ]]; then
  jq -es --slurpfile ui "$appearance" '
    def shortcut: [.mode, .keys, .action];
    if length != 1 or (.[0] | type) != "object" then
      error("invalid Rex Rune workspace; leaving it untouched")
    end
    | .[0] * ($ui[0] | del(.recorded_shortcuts))
    | reduce $ui[0].recorded_shortcuts[]? as $binding (.;
        .recorded_shortcuts |= (
          (. // []) | map(select(shortcut != ($binding | shortcut))) + [$binding]
        )
      )
  ' "$workspace" >"$tmp"
else
  cp "$appearance" "$tmp"
fi
mv -T "$tmp" "$workspace"
