#!/usr/bin/env bash
set -euo pipefail

: "${DESKTOP_SHELL:?DESKTOP_SHELL must be set}"
unit=screen-record.service
refresh() {
  if [[ $DESKTOP_SHELL == quickshell ]]; then
    qs ipc -c desktop call bar refresh recording >/dev/null 2>&1 || true
  else
    systemctl --user kill --kill-whom=main --signal=RTMIN+12 waybar.service 2>/dev/null || true
  fi
}

case "${1:-toggle}" in
  status)
    if systemctl --user --quiet is-active "$unit"; then
      description=$(systemctl --user show "$unit" --property=Description --value) || description=""
      if [[ $description =~ ^Recording:([0-9]+):(true|false)$ ]]; then
        printf '{"text":"● REC","tooltip":"Stop recording","started":%s,"mic":%s}\n' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
      else
        echo '{"text":"● REC","tooltip":"Stop recording"}'
      fi
    else
      echo '{"text":""}'
    fi
    exit 0 ;;
  capture)
    # Inside the transient unit: Waybar can now query the active state.
    shift
    refresh
    exec wf-recorder "$@" ;;
  toggle|mic) ;;
  *) echo 'usage: screen-record [toggle|mic|status]' >&2; exit 2 ;;
esac

if systemctl --user --quiet is-active "$unit"; then
  systemctl --user stop "$unit"
  exit 0
fi

region="$(slurp)" || exit 0
[[ -n $region ]] || exit 0
umask 077
mkdir -p "$HOME/Videos"
file="$HOME/Videos/recording-$(date +%F_%H-%M-%S-%N).mp4"
args=(-g "$region" -f "$file")
mic=false
if [[ ${1:-} == mic ]]; then args+=(--audio); mic=true; fi

# A single session-bound unit owns the encoder. SIGINT lets it finish the MP4
# before --wait returns, even if stop comes from the bar instead of a keybind.
trap refresh EXIT
if systemd-run --user --quiet --collect --wait --description="Recording:$EPOCHSECONDS:$mic" --unit="$unit" --service-type=exec \
  --property=PartOf=graphical-session.target --property=KillSignal=SIGINT --property=UMask=0077 \
  "$(command -v screen-record)" capture "${args[@]}" && [[ -s $file ]]; then
  notify-send --app-name=Recording 'Recording saved' "$file"
else
  notify-send --app-name=Recording --urgency=critical 'Recording failed' 'Check the screen-record.service journal.'
  exit 1
fi
