#!/usr/bin/env bash
# Rex's agents_fanout: create a JJ or Git workspace per name with
# `workspaces` (packages/workspaces) and start an agent on the same task in
# each, one tab apiece in the active Herdr workspace. Runs in a Herdr popup.
set -euo pipefail
: "${HERDR_REX_WATCH:?HERDR_REX_WATCH must be set}"
if [ "$HERDR_REX_WATCH" = 1 ]; then
  : "${HERDR_REX_SOCKET:?}" "${HERDR_REX_SESSION:?}"
fi

: "${HERDR_ACTIVE_WORKSPACE_ID:?HERDR_ACTIVE_WORKSPACE_ID must be set}"

fail() {
  echo "herdr-agents-fanout: $*" >&2
  read -r -p "Press Enter to close." _ || true
  exit 1
}

repo=${HERDR_ACTIVE_PANE_CWD:-}
[ -n "$repo" ] || fail "focus a terminal inside a repository first"
agent=${HERDR_FANOUT_AGENT:-claude}

read -r -e -p "Workspaces to create (names separated by spaces): " names || exit 0
[ -n "$names" ] || exit 0
read -r -e -p "Task for each agent (empty starts them idle): " task || exit 0

# Typed into each tab's own shell, which may be fish, so the task travels in
# the environment and the line stays valid in every shell.
launch=$agent
if [ -n "$task" ]; then
  launch="env FLEET_UNATTENDED=1 $agent \"\$HERDR_FANOUT_TASK\""
fi

started=()
read -r -a requested <<<"$names"
for name in "${requested[@]}"; do
  reply=$(workspaces create "$name" --no-open --repo "$repo") ||
    fail "$name: $(jq -r '.error.message' <<<"$reply" 2>/dev/null || printf '%s' "$reply") (already started: ${started[*]:-none})"
  path=$(jq -er '.result.workspace.path | strings | select(startswith("/"))' <<<"$reply") || fail "missing workspace path"
  if [ "$HERDR_REX_WATCH" = 1 ]; then
    jq -cn --arg name "$name" --arg cwd "$path" --arg agent "$agent" --arg task "$task" '
      {label:$name, focus:false, layout:{block:{flavor:"com.superlogical.terminal.shell",
        options:{cwd:$cwd, command:(if $task == "" then [$agent] else ["env","FLEET_UNATTENDED=1",$agent,$task] end),
          exit:{on_completion:false}}}}}' |
      rex --autostart=false --server "unix://$HERDR_REX_SOCKET" api call -s "$HERDR_REX_SESSION" session.new_window - >/dev/null ||
      fail "$name: could not start a Rex window (already started: ${started[*]:-none})"
    started+=("$name")
    continue
  fi
  tab=$(herdr tab create --workspace "$HERDR_ACTIVE_WORKSPACE_ID" --cwd "$path" --label "$name" \
    --env "HERDR_FANOUT_TASK=$task" --no-focus) ||
    fail "$name: could not open a tab (already started: ${started[*]:-none})"
  herdr pane run "$(jq -r '.result.root_pane.pane_id' <<<"$tab")" "$launch" >/dev/null
  started+=("$name")
done
