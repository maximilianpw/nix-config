#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "usage: screenshot {region|edit|output}" >&2
  exit 2
}

edit() {
  satty --filename "$1" --output-filename "$file" --copy-command wl-copy --early-exit
}

: "${DESKTOP_SHELL:?DESKTOP_SHELL must be set}"
umask 077
mode="${1:-region}"
case "$mode" in
  region | edit | output) ;;
  copy-file | edit-file)
    file="${2:-}"
    [[ ${file##*/} =~ ^shot-[0-9_-]+[.]png$ && ${file%/*} == "$HOME/Pictures" && -f $file ]] || usage
    if [[ $mode == copy-file ]]; then
      wl-copy --type image/png <"$file"
    else
      edit "$file"
    fi
    exit ;;
  *) usage ;;
esac

file="$HOME/Pictures/shot-$(date +'%F_%H-%M-%S-%N').png"

# Rectangles of windows on visible workspaces, so a click in slurp snaps to
# the window under it while a drag still selects a free region.
window_boxes() {
  hyprctl -j monitors | jq -r --argjson clients "$(hyprctl -j clients)" '
    [.[] | .activeWorkspace.id, .specialWorkspace.id | select(. != 0)] as $visible
    | $clients[]
    | select(.mapped and (.hidden | not) and (.workspace.id as $id | $visible | index($id)))
    | "\(.at[0]),\(.at[1]) \(.size[0])x\(.size[1])"
  '
}

# Freeze the screen while selecting so menus and tooltips stay put; an empty
# result means the selection was cancelled.
select_region() {
  local boxes region
  boxes="$(window_boxes)"
  hyprpicker --render-inactive --no-zoom >/dev/null 2>&1 &
  local picker=$!
  sleep 0.1
  region="$(slurp <<<"$boxes" 2>/dev/null)" || region=""
  kill "$picker" 2>/dev/null || true
  wait "$picker" 2>/dev/null || true
  printf '%s' "$region"
}

saved() {
  wl-copy --type image/png <"$file"
  if [[ $DESKTOP_SHELL == quickshell ]] && qs ipc -c desktop call bar screenshot "$file" >/dev/null 2>&1; then
    return
  fi
  (
    action="$(notify-send --app-name=Screenshot --icon="$file" --action=edit=Edit \
      "Screenshot copied" "Saved to ${file/#"$HOME"/\~}")" || exit 0
    if [[ $action == edit ]]; then
      edit "$file"
    fi
  ) &
}

mkdir -p "$(dirname "$file")"

case "$mode" in
  region)
    region="$(select_region)"
    [[ -n $region ]] || exit 0
    grim -g "$region" "$file"
    saved
    ;;
  edit)
    region="$(select_region)"
    [[ -n $region ]] || exit 0
    grim -g "$region" - | edit -
    ;;
  output)
    monitor="$(hyprctl -j monitors | jq -r '.[] | select(.focused) | .name')"
    grim -o "$monitor" "$file"
    saved
    ;;
esac
