#!/usr/bin/env bash
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$here/herdr-project-open.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "herdr-project-open test: $*" >&2
  exit 1
}

mkdir -p "$tmp/bin" "$tmp/proj/sub" "$tmp/project-other"
proj=$(realpath "$tmp/proj")
cat >"$tmp/bin/herdr" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$STUB_LOG"
case "$1 $2" in
  "pane list") cat "$STUB_PANES" ;;
  "workspace create") echo '{"result":{"workspace":{"workspace_id":"w9"},"root_pane":{"pane_id":"w9:p1"}}}' ;;
  *) echo '{"result":{}}' ;;
esac
EOF
chmod +x "$tmp/bin/herdr"
export PATH="$tmp/bin:$PATH" STUB_LOG="$tmp/log" STUB_PANES="$tmp/panes.json"

run() {
  : >"$STUB_LOG"
  printf '{"result":{"panes":[%s]}}' "$1" >"$STUB_PANES"
  bash "$script" "$proj" </dev/null >/dev/null
}

pane() {
  printf '{"workspace_id":"%s","cwd":"%s","foreground_cwd":%s}' "$1" "$2" "${3:-null}"
}

run "$(pane w1 "$proj/sub"),$(pane w2 "$proj")"
grep -qx "workspace focus w2" "$STUB_LOG" || fail "a terminal in the directory itself should win"

run "$(pane w1 "$tmp/project-other"),$(pane w3 "$proj/sub")"
grep -qx "workspace focus w3" "$STUB_LOG" || fail "a terminal inside the directory should be reused"

run "$(pane w1 "$tmp/elsewhere" "\"$proj\"")"
grep -qx "workspace focus w1" "$STUB_LOG" || fail "the foreground directory should take precedence over the shell's"

run "$(pane w1 "$tmp/project-other")"
grep -qx "workspace create --cwd $proj --label proj" "$STUB_LOG" || fail "a sibling with a shared prefix must not match"
grep -qx "pane split w9:p1 --direction right --ratio 0.6 --cwd $proj" "$STUB_LOG" || fail "the new workspace should get a shell beside the editor"
grep -qx "pane run w9:p1 nvim" "$STUB_LOG" || fail "the root pane should run Neovim"
[ "$(tail -n 1 "$STUB_LOG")" = "workspace focus w9" ] || fail "the new workspace should be focused last"
