#!/usr/bin/env bash
# Rex's project_open: show the workspace that has a terminal in a directory,
# or create one with Neovim beside a shell. Runs in a Herdr popup.
set -euo pipefail
: "${HERDR_REX_WATCH:?HERDR_REX_WATCH must be set}"

fail() {
  echo "herdr-project-open: $*" >&2
  read -r -p "Press Enter to close." _ || true
  exit 1
}

if [ $# -gt 0 ]; then
  dir=$1
else
  dir=$(zoxide query --list | fzf --prompt='project> ' --scheme=path --tiebreak=index) || exit 0
fi
# Terminals report physical directories; zoxide and people give logical ones.
dir=$(realpath -- "$dir") || fail "no such directory: $dir"

panes=$(herdr pane list) || fail "could not list panes"
# A terminal in the directory itself wins over one somewhere inside it.
workspace=$(jq -r --arg dir "$dir" '
  [.result.panes[]
    | (.foreground_cwd // .cwd) as $cwd
    | select($cwd != null)
    | if $cwd == $dir then {rank: 0, id: .workspace_id}
      elif ($cwd | startswith($dir + "/")) then {rank: 1, id: .workspace_id}
      else empty end]
  | sort_by(.rank) | first | .id // empty' <<<"$panes")

if [ -n "$workspace" ]; then
  exec herdr workspace focus "$workspace" >/dev/null
fi

if [ "$HERDR_REX_WATCH" = 1 ]; then
  : "${HERDR_REX_SOCKET:?}"
  session=$(jq -cn --arg cwd "$dir" --arg name "$(basename -- "$dir")" '
    def terminal($extra): {block:{flavor:"com.superlogical.terminal.shell", options:({cwd:$cwd} + $extra)}};
    {label:$name, initial_windows:[{layout:{split:{
      direction:"horizontal", ratio:0.6,
      before:terminal({initial_input:"nvim\n"}), after:terminal({})
    }}}]}' |
    rex --autostart=false --server "unix://$HERDR_REX_SOCKET" api call session.create - |
    jq -er '.session_id | strings | select(length > 0)') || fail "could not create the local Rex session"

  # Wait only for this exact mirror. A slow watcher must never cause a
  # second launch or focus a different project with the same label.
  for ((i = 0; i < 50; i++)); do
    workspace=$(herdr workspace list | jq -r --arg socket "$HERDR_REX_SOCKET" --arg session "$session" '
      first(.result.workspaces[] | select(.tokens.rex_server == $socket and .tokens.rex_session == $session)
        | .workspace_id) // empty')
    if [ -n "$workspace" ]; then
      exec herdr workspace focus "$workspace" >/dev/null
    fi
    sleep 0.1
  done
  fail "Rex session $session started but its Herdr workspace is not visible yet"
fi

created=$(herdr workspace create --cwd "$dir" --label "$(basename -- "$dir")") || fail "could not create a workspace"
editor=$(jq -r '.result.root_pane.pane_id' <<<"$created")
herdr pane split "$editor" --direction right --ratio 0.6 --cwd "$dir" >/dev/null
herdr pane run "$editor" nvim >/dev/null
exec herdr workspace focus "$(jq -r '.result.workspace.workspace_id' <<<"$created")" >/dev/null
