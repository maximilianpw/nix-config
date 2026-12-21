#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
bin=$(mktemp -d)
trap 'rm -rf "$bin"' EXIT
export PATH="$bin:$PATH"
cat >"$bin/dcal" <<'EOF'
#!/usr/bin/env bash
case "$*" in
  'ipc calendars.list')
    [[ -z ${OFFLINE:-} ]] || exit 1
    echo '[{"id":"a","hidden":false},{"id":"b","hidden":true}]' ;;
  'ipc events.list from=first to=last')
    echo '{"events":[{"summary":"Meeting","calendarId":"a","description":"Sensitive"},
      {"calendarId":"a","status":"cancelled"},{"calendarId":"b"},{"calendarId":"unknown"}]}' ;;
  *) exit 2 ;;
esac
EOF
chmod +x "$bin/dcal"
bash desktop-agenda.sh first last | jq -e 'length == 1 and .[0].summary == "Meeting" and (.[0] | has("description") | not)' >/dev/null
if OFFLINE=1 bash desktop-agenda.sh first last >"$bin/result" 2>/dev/null; then exit 1; fi
[[ ! -s $bin/result ]]
echo 'Desktop calendar visibility tests passed'
