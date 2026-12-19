#!/usr/bin/env bash
set -euo pipefail

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
export DESKTOP_SHELL=waybar
export PATH="$tmpdir:$PATH" HOME="$tmpdir/home with spaces" LOG="$tmpdir/log"
cp "$(dirname "${BASH_SOURCE[0]}")/screen-record.sh" "$tmpdir/screen-record"
cat >"$tmpdir/slurp" <<'EOF'
#!/usr/bin/env bash
[[ -n ${REGION:-} ]] || exit 1
echo "$REGION"
EOF
cat >"$tmpdir/systemctl" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  '--user --quiet is-active screen-record.service') [[ -f $LOG.active ]] ;;
  '--user stop screen-record.service') rm "$LOG.active" ;;
  '--user kill --kill-whom=main --signal=RTMIN+12 waybar.service') echo refresh >>"$LOG" ;;
  *) exit 99 ;;
esac
EOF
cat >"$tmpdir/systemd-run" <<'EOF'
#!/usr/bin/env bash
set -eu
printf '%s\n' "$@" >"$LOG.unit"
while [[ $1 == --* ]]; do shift; done
touch "$LOG.active"
trap 'rm -f "$LOG.active"' EXIT
"$@"
EOF
cat >"$tmpdir/wf-recorder" <<'EOF'
#!/usr/bin/env bash
set -eu
[[ $1 == -g && $2 == "$REGION" && $3 == -f && $4 == "$HOME"/Videos/*.mp4 ]] || exit 3
screen-record status | jq -e '.text | contains("REC")' >/dev/null
printf '%s\n' "$@" >"$LOG.args"
[[ -z ${FAIL:-} ]] || exit 4
echo video >"$4"
EOF
cat >"$tmpdir/notify-send" <<'EOF'
#!/usr/bin/env bash
echo "$*" >>"$LOG"
EOF
cat >"$tmpdir/noctalia" <<'EOF'
#!/usr/bin/env bash
echo "${0##*/} $*" >>"$LOG"
EOF
ln -s noctalia "$tmpdir/qs"
chmod +x "$tmpdir"/*

screen-record status | jq -e '.text == ""' >/dev/null
screen-record
[[ ! -e $LOG.unit ]] # cancelled selection
export REGION='12,12 400x300'
screen-record
grep -qx -- '--property=KillSignal=SIGINT' "$LOG.unit"
grep -qx -- '--property=PartOf=graphical-session.target' "$LOG.unit"
[[ $(wc -l <"$LOG.args") == 4 ]] # no microphone by default
[[ $(grep -cx refresh "$LOG") == 2 ]]
grep -q 'Recording saved' "$LOG"
DESKTOP_SHELL=noctalia screen-record mic
[[ $(grep -cx 'noctalia msg plugin maxpw/desktop:recording all refresh' "$LOG") == 2 ]]
grep -qx -- '--audio' "$LOG.args"
DESKTOP_SHELL=quickshell screen-record
[[ $(grep -cx 'qs ipc -c desktop call bar refresh recording' "$LOG") == 2 ]]

touch "$LOG.active"
screen-record
[[ ! -e $LOG.active ]]
: >"$LOG"
if FAIL=1 screen-record; then exit 1; fi
grep -q 'Recording failed' "$LOG"
if grep -q 'Recording saved' "$LOG"; then exit 1; fi
echo 'screen recording tests passed'
