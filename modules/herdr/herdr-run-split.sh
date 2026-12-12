#!/usr/bin/env bash
# Rex's run_split: run a command in a split beside the focused pane, replacing
# the tab's previous run; the split zooms when the command fails. Runs in a
# Herdr popup, which passes the HERDR_ACTIVE_* context.
set -euo pipefail

: "${HERDR_ACTIVE_PANE_ID:?HERDR_ACTIVE_PANE_ID must be set}"
: "${HERDR_ACTIVE_TAB_ID:?HERDR_ACTIVE_TAB_ID must be set}"

fail() {
  echo "herdr-run-split: $*" >&2
  read -r -p "Press Enter to close." _ || true
  exit 1
}

label_prefix="run "
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/herdr"
last_file="$state_dir/run-split-last-command"
last=$(cat -- "$last_file" 2>/dev/null || true)

if [ $# -gt 0 ]; then
  cmd=$1
else
  read -r -e -i "$last" -p "run> " cmd || exit 0
fi
[ -n "$cmd" ] || exit 0
mkdir -p -- "$state_dir"
printf '%s\n' "$cmd" >"$last_file"

panes=$(herdr pane list) || fail "could not list panes"
jq -r --arg tab "$HERDR_ACTIVE_TAB_ID" --arg prefix "$label_prefix" '
  .result.panes[] | select(.tab_id == $tab and ((.label // "") | startswith($prefix))) | .pane_id' <<<"$panes" |
  while read -r previous; do
    herdr pane close "$previous" >/dev/null
  done

# Panes get no HERDR_BIN_PATH, so the split is told which herdr to call back.
split_args=(--direction right --no-focus --env "HERDR_RUN_SPLIT_COMMAND=$cmd" --env "HERDR_RUN_SPLIT_HERDR=$(command -v herdr)")
if [ -n "${HERDR_ACTIVE_PANE_CWD:-}" ]; then
  split_args+=(--cwd "$HERDR_ACTIVE_PANE_CWD")
fi
split=$(herdr pane split "$HERDR_ACTIVE_PANE_ID" "${split_args[@]}") || fail "could not split the pane"
pane=$(jq -r '.result.pane.pane_id' <<<"$split")
herdr pane rename "$pane" "${label_prefix}${cmd:0:120}" >/dev/null

# Typed into the pane's own shell, which may be fish, so the command travels
# in the environment and this line stays valid in every shell.
# shellcheck disable=SC2016
herdr pane run "$pane" 'sh -c '\''eval "$HERDR_RUN_SPLIT_COMMAND"; code=$?; [ "$code" -eq 0 ] || "$HERDR_RUN_SPLIT_HERDR" pane zoom "$HERDR_PANE_ID" --on; exit "$code"'\''' >/dev/null
