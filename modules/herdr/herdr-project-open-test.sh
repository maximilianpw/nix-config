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
  "workspace list")
    if [ ! -e "$STUB_LOG.first" ]; then
      touch "$STUB_LOG.first"
      echo '{"result":{"workspaces":[]}}'
    else
      jq -nc --arg socket "$HERDR_REX_SOCKET" '{result:{workspaces:[
        {workspace_id:"w7",tokens:{rex_session:"s1",rex_server:"away"}},
        {workspace_id:"w8",tokens:{rex_session:"s1",rex_server:$socket}}]}}'
    fi ;;
  "pane list") cat "$STUB_PANES" ;;
  "workspace create") echo '{"result":{"workspace":{"workspace_id":"w9"},"root_pane":{"pane_id":"w9:p1"}}}' ;;
  *) echo '{"result":{}}' ;;
esac
EOF
chmod +x "$tmp/bin/herdr"
export PATH="$tmp/bin:$PATH" STUB_LOG="$tmp/log" STUB_PANES="$tmp/panes.json"
export HERDR_REX_WATCH=0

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

export HERDR_REX_WATCH=1 HERDR_REX_SOCKET="$tmp/local"
cat >"$tmp/bin/rex" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$STUB_LOG"
cat >"$STUB_LOG.json"
echo '{"session_id":"s1"}'
STUB
chmod +x "$tmp/bin/rex"
run ""
[ "$(grep -c 'session.create' "$STUB_LOG")" = 1 ] || fail "Rex should create the project once"
grep -qx "workspace focus w8" "$STUB_LOG" || fail "only the right mirror may receive focus"
if grep -Eq 'pane run|pane split|workspace create' "$STUB_LOG"; then
  fail "the watcher owns terminal attachment"
fi
jq -e --arg cwd "$proj" '.initial_windows[0].layout.split | .before.block.options.initial_input == "nvim\n"
  and .before.block.options.cwd == $cwd and .after.block.options.cwd == $cwd' "$STUB_LOG.json" >/dev/null ||
  fail "wrong editor layout"
