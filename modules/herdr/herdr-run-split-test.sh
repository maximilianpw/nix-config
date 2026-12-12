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
export HERDR_ACTIVE_PANE_ID=w1:p1 HERDR_ACTIVE_TAB_ID=w1:t1 HERDR_ACTIVE_PANE_CWD=/work/repo

bash "$script" 'make check' </dev/null

grep -qx "pane close w1:p2" "$STUB_LOG" || fail "the tab's previous run should close"
if grep -q "pane close w1:p[134]" "$STUB_LOG"; then
  fail "only run panes in the active tab may close"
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
