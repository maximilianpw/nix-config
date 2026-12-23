#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
workspace=$dir/rune/workspace.json
ui=$dir/appearance.json
apply() { bash ./rune-appearance.sh "$workspace" "$ui"; }

echo '{"vertical_tabs":true,"terminal":{"font":{"weight":500}}}' >"$ui"
apply
cmp "$ui" "$workspace"
[[ $(stat -c %a "$workspace" 2>/dev/null || stat -f %Lp "$workspace") == 600 ]]

# Keep app-owned history, nested options and unknown future fields.
echo '{"hosts":[{"label":"test"}],"sessions":{"test":"id"},"vertical_tabs":false,"terminal":{"font":{"weight":400,"spacing":2}},"future":1}' >"$workspace"
apply
apply
jq -e '.hosts == [{"label":"test"}] and .sessions.test == "id" and .future == 1
  and .vertical_tabs and .terminal.font == {weight:500,spacing:2}' "$workspace" >/dev/null

# Only remove the session switcher, preserving other recordings and modes.
echo '{"recorded_shortcuts":[{"keys":["ctrl+k"],"action":"session.switch","remove":true}]}' >"$ui"
echo '{"recorded_shortcuts":[{"keys":["ctrl+k"],"action":"session.switch"},{"keys":["ctrl+k"],"action":"session.switch","mode":"test"},{"keys":["alt+x"],"action":"pane.zoom"}]}' >"$workspace"
apply
apply
jq -e --slurpfile ui "$ui" '.recorded_shortcuts == [
  {keys:["ctrl+k"],action:"session.switch",mode:"test"},
  {keys:["alt+x"],action:"pane.zoom"}
] + $ui[0].recorded_shortcuts' "$workspace" >/dev/null

for invalid in '' '{' 'null' '{} {}'; do
  echo "$invalid" >"$workspace"
  if apply 2>/dev/null; then exit 1; fi
  [[ $(<"$workspace") == "$invalid" ]]
done
ln -sf "$ui" "$workspace"
if apply 2>/dev/null; then exit 1; fi
[[ -L $workspace ]]
echo 'Rex Rune appearance tests passed'
