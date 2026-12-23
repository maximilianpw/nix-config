#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$script_dir/screenshot.sh"

command -v jq >/dev/null || {
  echo "jq not on PATH; run inside 'nix develop'" >&2
  exit 1
}

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
mkdir -p "$tmpdir/bin" "$tmpdir/home"
log="$tmpdir/calls.log"

stub() {
  local name=$1 body=$2
  printf '#!/usr/bin/env bash\nset -euo pipefail\n%s\n' "$body" >"$tmpdir/bin/$name"
  chmod +x "$tmpdir/bin/$name"
}

stub hyprctl '
case "$*" in
  "-j monitors") cat "$TEST_DIR/monitors.json" ;;
  "-j clients") cat "$TEST_DIR/clients.json" ;;
  *) echo "unexpected hyprctl $*" >&2; exit 99 ;;
esac'
stub hyprpicker 'echo "hyprpicker $*" >>"$TEST_LOG"; sleep 5'
stub slurp 'cat >"$TEST_DIR/slurp.stdin"; [[ -n ${TEST_REGION:-} ]] || exit 1; printf "%s\n" "$TEST_REGION"'
stub grim '
echo "grim $*" >>"$TEST_LOG"
out="${*: -1}"
if [[ $out == - ]]; then printf PNG; else printf PNG >"$out"; fi'
stub wl-copy 'echo "wl-copy $* $(cat)" >>"$TEST_LOG"'
stub notify-send 'echo "notify-send $*" >>"$TEST_LOG"; [[ -z ${TEST_ACTION:-} ]] || echo "$TEST_ACTION"'
stub satty '
if [[ $2 == - ]]; then [[ $(cat) == PNG ]]; fi
echo "satty $*" >>"$TEST_LOG"'

stub qs 'echo "qs $*" >>"$TEST_LOG"; exit "${TEST_QS_EXIT:-0}"'
export PATH="$tmpdir/bin:$PATH" HOME="$tmpdir/home" TEST_DIR="$tmpdir" TEST_LOG="$log"

cat >"$tmpdir/monitors.json" <<'EOF'
[
  {"name": "eDP-1", "focused": true, "activeWorkspace": {"id": 1}, "specialWorkspace": {"id": 0}},
  {"name": "DP-1", "focused": false, "activeWorkspace": {"id": 4}, "specialWorkspace": {"id": -98}}
]
EOF
cat >"$tmpdir/clients.json" <<'EOF'
[
  {"mapped": true, "hidden": false, "workspace": {"id": 1}, "at": [0, 0], "size": [800, 600]},
  {"mapped": true, "hidden": false, "workspace": {"id": 2}, "at": [5, 5], "size": [10, 10]},
  {"mapped": true, "hidden": true, "workspace": {"id": 1}, "at": [6, 6], "size": [10, 10]},
  {"mapped": true, "hidden": false, "workspace": {"id": -98}, "at": [1800, 40], "size": [400, 300]}
]
EOF

fail() {
  echo "FAIL: $*" >&2
  echo "--- calls:" >&2
  cat "$log" >&2 2>/dev/null || true
  exit 1
}

reset() {
  : >"$log"
  rm -rf "$tmpdir/home/Pictures"
}

# Region: only windows on visible workspaces are offered, the shot is saved
# and copied, and without a running bar the notification's Edit action opens
# satty on that file.
reset
TEST_REGION="10,20 300x200" TEST_ACTION=edit TEST_QS_EXIT=1 bash "$script" region
wait
[[ $(cat "$tmpdir/slurp.stdin") == $'0,0 800x600\n1800,40 400x300' ]] ||
  fail "slurp boxes: $(cat "$tmpdir/slurp.stdin")"
shot=$(find "$tmpdir/home/Pictures" -name 'shot-*.png')
[[ -n $shot ]] || fail "no screenshot saved"
grep -qx "grim -g 10,20 300x200 $shot" "$log" || fail "grim region"
grep -qx "wl-copy --type image/png PNG" "$log" || fail "image not copied"
for _ in {1..50}; do grep -q '^satty' "$log" && break; sleep 0.1; done
grep -q "^satty --filename $shot --output-filename $shot" "$log" || fail "edit action"
grep -q '^hyprpicker --render-inactive --no-zoom' "$log" || fail "screen not frozen"

# Cancelling the selection takes no screenshot.
reset
bash "$script" region
! grep -q '^grim' "$log" || fail "grim ran after cancel"

# Output captures the focused monitor and previews it in the bar.
reset
bash "$script" output
grep -q '^grim -o eDP-1 ' "$log" || fail "output monitor"
shot=$(find "$tmpdir/home/Pictures" -name 'shot-*.png')
grep -Fxq "qs ipc -c desktop call bar screenshot $shot" "$log" || fail "preview IPC"
! grep -F "notify-send" "$log" | grep -Fq "$shot" || fail "duplicate notification"
bash "$script" copy-file "$shot"
bash "$script" edit-file "$shot"
[[ $(grep -c '^wl-copy' "$log") == 2 ]] || fail "copy again"
grep -Fq "satty --filename $shot" "$log" || fail "annotate preview"
if bash "$script" copy-file "$log" 2>/dev/null; then fail "arbitrary file copied"; fi

# Edit pipes the region straight into satty.
reset
TEST_REGION="1,2 3x4" bash "$script" edit
grep -qx 'grim -g 1,2 3x4 -' "$log" || fail "edit grim"
grep -q '^satty --filename - ' "$log" || fail "edit satty"

# Unknown modes are rejected.
if bash "$script" bogus 2>/dev/null; then fail "bogus mode accepted"; fi

echo "screenshot tests passed"
