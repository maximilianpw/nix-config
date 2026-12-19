#!/usr/bin/env bash
set -euo pipefail

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")/waybar/scripts" && pwd)
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
export PATH="$tmpdir:$PATH" LOG="$tmpdir/log"

cat >"$tmpdir/ip" <<'EOF'
#!/usr/bin/env bash
[[ -n ${ROUTE:-} ]] || exit 2
echo "$ROUTE"
EOF
cat >"$tmpdir/vicinae" <<'EOF'
#!/usr/bin/env bash
cat >"$LOG.menu"
echo "${CHOICE:-}"
EOF
cat >"$tmpdir/wl-copy" <<'EOF'
#!/usr/bin/env bash
cat >"$LOG.clipboard"
EOF
for command in systemctl qs noctalia tui-popup nmcli nm-connection-editor ghostty notify-send; do
  cat >"$tmpdir/$command" <<'EOF'
#!/usr/bin/env bash
echo "${0##*/} $*" >>"$LOG"
exit "${EXIT_CODE:-0}"
EOF
done
chmod +x "$tmpdir"/*

# Offline: joining still works, no copy actions or password handler.
CHOICE='Wi-Fi manager' "$scripts/network" menu
grep -qx 'Wi-Fi manager' "$LOG.menu"
if grep -q '^Copy' "$LOG.menu"; then exit 1; fi
[[ $(<"$LOG") == 'tui-popup wifitui' ]]

export ROUTE='[{"prefsrc":"192.0.2.12","gateway":"192.0.2.1"}]'
CHOICE='Copy gateway' "$scripts/network" menu
[[ $(<"$LOG.clipboard") == 192.0.2.1 ]]
CHOICE='Copy IP address' "$scripts/network" menu
[[ $(<"$LOG.clipboard") == 192.0.2.12 ]]
"$scripts/network" editor
grep -qx 'nm-connection-editor ' "$LOG"

# A missing or restarting bar must not make an otherwise successful action fail.
for status in 0 1 5; do
  : >"$LOG"
  DESKTOP_SHELL=waybar EXIT_CODE=$status "$scripts/tailscale" refresh
  DESKTOP_SHELL=quickshell EXIT_CODE=$status "$scripts/tailscale" refresh
  DESKTOP_SHELL=noctalia EXIT_CODE=$status "$scripts/tailscale" refresh
  grep -qx 'qs ipc -c desktop call bar refresh tailscale' "$LOG"
  grep -qx 'noctalia msg plugin maxpw/desktop:tailscale all refresh' "$LOG"
  grep -qx 'systemctl --user kill --kill-whom=main --signal=RTMIN+8 waybar.service' "$LOG"
done
echo 'network menu and bar refresh tests passed'
