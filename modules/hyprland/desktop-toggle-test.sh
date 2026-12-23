#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$script_dir/desktop-toggle.sh"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
mkdir -p "$tmpdir/bin"
log="$tmpdir/calls.log"

cat >"$tmpdir/bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ ${1:-} == hyprsunset ]] || { echo "unexpected hyprctl $*" >&2; exit 99; }
[[ -f $TEST_DIR/sunset ]] || { echo "Couldn't connect" >&2; exit 1; }
case "${2:-}" in
  temperature)
    if [[ -n ${3:-} ]]; then
      echo "$3" >"$TEST_DIR/sunset"
      echo false >"$TEST_DIR/identity"
      echo ok
    else
      cat "$TEST_DIR/sunset"
    fi ;;
  identity)
    case "${3:-}" in
      get) cat "$TEST_DIR/identity" ;;
      '') echo true >"$TEST_DIR/identity"; echo ok ;;
      *) exit 99 ;;
    esac ;;
  *) exit 99 ;;
esac
EOF
cat >"$tmpdir/bin/systemctl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
echo "systemctl $*" >>"$TEST_LOG"
case "$*" in
  "--user --quiet is-active stay-awake.service") [[ -f $TEST_DIR/awake ]] ;;
  "--user stop stay-awake.service") rm -f "$TEST_DIR/awake" ;;
  *) exit 99 ;;
esac
EOF
cat >"$tmpdir/bin/systemd-run" <<'EOF'
#!/usr/bin/env bash
echo "systemd-run $*" >>"$TEST_LOG"
touch "$TEST_DIR/awake"
EOF
cat >"$tmpdir/bin/notify-send" <<'EOF'
#!/usr/bin/env bash
echo "notify ${*: -1}" >>"$TEST_LOG"
EOF
cat >"$tmpdir/bin/qs" <<'EOF'
#!/usr/bin/env bash
echo "${0##*/} $*" >>"$TEST_LOG"
EOF
chmod +x "$tmpdir/bin/"*

export PATH="$tmpdir/bin:$PATH" TEST_DIR="$tmpdir" TEST_LOG="$log" NIGHTLIGHT_TEMPERATURE=3700

fail() {
  echo "FAIL: $*" >&2
  cat "$log" >&2 2>/dev/null || true
  exit 1
}

# Night light without hyprsunset reports unavailable rather than failing.
[[ $(bash "$script" nightlight status) == *'"class":"unavailable"'* ]] || fail "unavailable status"

if bash "$script" nightlight; then fail "toggled unavailable nightlight"; fi
grep -qx 'notify Night light unavailable' "$log" || fail "unavailable nightlight not announced"

echo 6000 >"$tmpdir/sunset"
echo false >"$tmpdir/identity"
[[ $(bash "$script" nightlight status) == *'"class":"off"'* ]] || fail "off status"

: >"$log"
bash "$script" nightlight
[[ $(cat "$tmpdir/sunset") == 3700 ]] || fail "nightlight not turned on"
grep -qx 'qs ipc -c desktop call bar refresh nightlight' "$log" || fail "bar not refreshed for nightlight"
[[ $(bash "$script" nightlight status) == *'"class":"on","tooltip":"Night light on (3700K)"'* ]] || fail "on status"

bash "$script" nightlight toggle
# Identity bypasses the colour filter without changing the saved temperature.
[[ $(cat "$tmpdir/identity") == true && $(cat "$tmpdir/sunset") == 3700 ]] || fail "nightlight not bypassed"
[[ $(bash "$script" nightlight status) == *'"class":"off"'* ]] || fail "bypassed filter reported on"
bash "$script" nightlight toggle
[[ $(cat "$tmpdir/identity") == false ]] || fail "nightlight not re-enabled"
[[ $(bash "$script" nightlight status) == *'"class":"on"'* ]] || fail "re-enabled filter reported off"

# Idle holds a systemd idle inhibitor in a transient unit instead of stopping
# hypridle.
[[ $(bash "$script" idle status) == *'"class":"idle"'* ]] || fail "idle status"
: >"$log"
bash "$script" idle
grep -q '^systemd-run --user --quiet --unit=stay-awake .* --collect --property=PartOf=graphical-session.target systemd-inhibit --what=idle .* sleep 2h$' "$log" ||
  fail "inhibitor not started"
grep -qx 'qs ipc -c desktop call bar refresh idle' "$log" || fail "bar not refreshed for idle"
grep -qx 'notify Staying awake: idle lock paused for 2h' "$log" || fail "idle not announced"
[[ $(bash "$script" idle status) == *'"class":"awake"'* ]] || fail "awake status"
bash "$script" idle
grep -qx 'systemctl --user stop stay-awake.service' "$log" || fail "inhibitor not stopped"
[[ ! -f $tmpdir/awake ]] || fail "still awake"

if bash "$script" bogus 2>/dev/null; then fail "bogus feature accepted"; fi
if bash "$script" idle bogus 2>/dev/null; then fail "bogus action accepted"; fi

echo "desktop-toggle tests passed"
