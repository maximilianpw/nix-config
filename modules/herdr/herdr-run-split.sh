#!/usr/bin/env bash
# Rex's run_split: run a command in a split beside the focused pane.
# Leave previous runs alone. Zoom the split on failure. Runs in a
# Herdr popup, which passes the HERDR_ACTIVE_* context.
set -euo pipefail

: "${HERDR_ACTIVE_PANE_ID:?HERDR_ACTIVE_PANE_ID must be set}"
: "${HERDR_REX_WATCH:?HERDR_REX_WATCH must be set}"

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
umask 077
mkdir -p -- "$state_dir"
printf '%s\n' "$cmd" >"$last_file"

if [ "$HERDR_REX_WATCH" = 1 ]; then
  : "${HERDR_REX_SOCKET:?}" "${HERDR_REX_SESSION:?}" "${HERDR_REX_BLOCK:?}" "${HERDR_ACTIVE_PANE_CWD:?}"
  # Keep the entire command in one argument, even with embedded newlines.
  # shellcheck disable=SC2016
  runner='sh -c "$1"; code=$?; [ "$code" -eq 0 ] || rex zoom "$REX_BLOCK" --on; exit "$code"'
  jq -cn --arg anchor "$HERDR_REX_BLOCK" --arg cwd "$HERDR_ACTIVE_PANE_CWD" \
    --arg label "${label_prefix}${cmd:0:120}" --arg cmd "$cmd" --arg runner "$runner" '
    {anchor_id:$anchor, direction:"horizontal", side:"after", ratio:0.5, focus:false,
     layout:{block:{flavor:"com.superlogical.terminal.shell", label:$label,
       options:{cwd:$cwd, command:["sh","-c",$runner,"sh",$cmd], exit:{on_completion:false}}}}}' |
    rex --autostart=false --server "unix://$HERDR_REX_SOCKET" api call -s "$HERDR_REX_SESSION" session.new_split - >/dev/null
  exit 0
fi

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
