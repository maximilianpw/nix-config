#!/usr/bin/env bash
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$here/herdr-run-split.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "herdr-run-split test: $*" >&2
  exit 1
}

mkdir -p "$tmp/bin"
cat >"$tmp/bin/herdr" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"$STUB_LOG"
case "$1 $2" in
  "pane list")
    echo '{"result":{"panes":[
      {"pane_id":"w1:p1","tab_id":"w1:t1","label":null},
      {"pane_id":"w1:p2","tab_id":"w1:t1","label":"run make test"},
      {"pane_id":"w1:p3","tab_id":"w1:t2","label":"run make lint"},
      {"pane_id":"w1:p4","tab_id":"w1:t1","label":"runner"}]}}' ;;
  "pane split") echo '{"result":{"pane":{"pane_id":"w1:p5"}}}' ;;
  *) echo '{"result":{}}' ;;
esac
EOF
chmod +x "$tmp/bin/herdr"
export PATH="$tmp/bin:$PATH" STUB_LOG="$tmp/log" XDG_STATE_HOME="$tmp/state"
export HERDR_REX_WATCH=0
export HERDR_ACTIVE_PANE_ID=w1:p1 HERDR_ACTIVE_TAB_ID=w1:t1 HERDR_ACTIVE_PANE_CWD=/work/repo

bash "$script" 'make check' </dev/null

if grep -q "pane close" "$STUB_LOG"; then
  fail "a prior run might still be active"
fi
grep -qx "pane split w1:p1 --direction right --no-focus --env HERDR_RUN_SPLIT_COMMAND=make check --env HERDR_RUN_SPLIT_HERDR=$tmp/bin/herdr --cwd /work/repo" "$STUB_LOG" ||
  fail "the split should carry the command, the herdr path and the focused directory"
grep -qx "pane rename w1:p5 run make check" "$STUB_LOG" || fail "the split should be labelled as a run"
# shellcheck disable=SC2016
grep -qF 'pane run w1:p5 sh -c '\''eval "$HERDR_RUN_SPLIT_COMMAND"' "$STUB_LOG" || fail "the split should run the command"
[ "$(cat "$tmp/state/herdr/run-split-last-command")" = "make check" ] || fail "the command should be remembered"

: >"$STUB_LOG"
bash "$script" </dev/null || true
if grep -q "pane split" "$STUB_LOG"; then
  fail "no command should mean no split"
fi

export HERDR_REX_WATCH=1 HERDR_REX_SOCKET="$tmp/local" HERDR_REX_SESSION=s1 HERDR_REX_BLOCK=b1
cat >"$tmp/bin/rex" <<'STUB'
#!/usr/bin/env bash
echo "$*" >>"$STUB_LOG"
cat >>"$STUB_LOG.json"
STUB
chmod +x "$tmp/bin/rex"
: >"$STUB_LOG"
cmd='printf "%s" "a $variable"'
bash "$script" "$cmd" </dev/null
[ "$(cat "$STUB_LOG")" = "--autostart=false --server unix://$tmp/local api call -s s1 session.new_split -" ] ||
  fail "only Rex should launch a mirrored split"
jq -e --arg cmd "$cmd" '.anchor_id == "b1" and (.layout.block.options |
  .cwd == "/work/repo" and .command[-1] == $cmd)' "$STUB_LOG.json" >/dev/null || fail "wrong split payload"

cat >"$tmp/bin/workspaces" <<'STUB'
#!/usr/bin/env bash
echo '{"result":{"workspace":{"path":"/work/with spaces"}}}'
STUB
chmod +x "$tmp/bin/workspaces"
: >"$STUB_LOG"
: >"$STUB_LOG.json"
export HERDR_ACTIVE_WORKSPACE_ID=w1
printf 'test\n%s\n' "$cmd" | bash "$here/herdr-agents-fanout.sh"
[ "$(cat "$STUB_LOG")" = "--autostart=false --server unix://$tmp/local api call -s s1 session.new_window -" ] ||
  fail "only Rex should start the agent"
jq -e --arg cmd "$cmd" '.layout.block.options | .cwd == "/work/with spaces" and .command == ["env","FLEET_UNATTENDED=1","claude",$cmd]' "$STUB_LOG.json" >/dev/null ||
  fail "task should stay a single argument"
