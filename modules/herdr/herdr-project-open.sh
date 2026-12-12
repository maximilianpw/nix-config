#!/usr/bin/env bash
# Rex's project_open: show the workspace that has a terminal in a directory,
# or create one with Neovim beside a shell. Runs in a Herdr popup.
set -euo pipefail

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

created=$(herdr workspace create --cwd "$dir" --label "$(basename -- "$dir")") || fail "could not create a workspace"
editor=$(jq -r '.result.root_pane.pane_id' <<<"$created")
herdr pane split "$editor" --direction right --ratio 0.6 --cwd "$dir" >/dev/null
herdr pane run "$editor" nvim >/dev/null
exec herdr workspace focus "$(jq -r '.result.workspace.workspace_id' <<<"$created")" >/dev/null
