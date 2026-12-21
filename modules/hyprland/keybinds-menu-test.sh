#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$script_dir/keybinds-menu.sh"

command -v jq >/dev/null || {
  echo "jq not on PATH; run inside 'nix develop'" >&2
  exit 1
}

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
mkdir -p "$tmpdir/bin"

cat >"$tmpdir/bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
[[ $* == "-j binds" ]] || { echo "unexpected hyprctl $*" >&2; exit 99; }
cat <<'JSON'
[
  {"modmask": 64, "key": "Q", "submap": "", "has_description": true, "description": "Close window"},
  {"modmask": 69, "key": "Right", "submap": "", "has_description": true, "description": "Move window to next workspace"},
  {"modmask": 77, "key": "1", "submap": "", "has_description": true, "description": "Focus or launch Helium"},
  {"modmask": 64, "key": "mouse:272", "submap": "", "has_description": true, "description": "Move window"},
  {"modmask": 0, "key": "H", "submap": "resize", "has_description": true, "description": "Shrink width"},
  {"modmask": 72, "key": "SPACE", "submap": "", "has_description": true, "description": "Cycle workspace layout"},
  {"modmask": 64, "key": "X", "submap": "", "has_description": false, "description": ""}
]
JSON
EOF
cat >"$tmpdir/bin/vicinae" <<'EOF'
#!/usr/bin/env bash
cat >"$TEST_MENU"
exit 1
EOF
chmod +x "$tmpdir/bin/hyprctl" "$tmpdir/bin/vicinae"

export PATH="$tmpdir/bin:$PATH" TEST_MENU="$tmpdir/menu"

# A dismissed menu (vicinae exits non-zero) is not an error.
bash "$script"

expected="SUPER + Q  —  Close window
SUPER + CTRL + SHIFT + Right  —  Move window to next workspace
HYPER + 1  —  Focus or launch Helium
SUPER + Left drag  —  Move window
[resize] H  —  Shrink width
SUPER + ALT + SPACE  —  Cycle workspace layout"

if [[ $(cat "$TEST_MENU") != "$expected" ]]; then
  echo "FAIL: menu rows differ" >&2
  diff <(printf '%s\n' "$expected") "$TEST_MENU" >&2 || true
  exit 1
fi

[[ $(bash "$script" --list) == "$expected" ]]
echo "keybinds-menu tests passed"
