#!/usr/bin/env bash
set -euo pipefail

# Run only inside the Nix check's disposable session, never on a user's desktop.
[[ $XDG_RUNTIME_DIR == "$PWD/run" && $WLR_BACKENDS == headless ]]
echo 'output * mode 1440x900' >sway.conf
sway --config "$PWD/sway.conf" >sway.log 2>&1 &
wm=$!
trap 'kill "${shell:-}" "$wm" 2>/dev/null || true' EXIT
export WAYLAND_DISPLAY=wayland-1
until [[ -S $XDG_RUNTIME_DIR/$WAYLAND_DISPLAY ]]; do
  kill -0 "$wm" || { cat sway.log; exit 1; }
  sleep 0.05
done
qs -c desktop >shell.log 2>&1 &
shell=$!
ipc() { qs ipc -c desktop call bar "$@"; }
until ipc panel controls >/dev/null 2>&1; do
  kill -0 "$shell" || { cat shell.log; exit 1; }
  sleep 0.05
done
notify-send -t 100 'Quickshell test' 'Check expiry and history'
notify-send -t 4000 -A default=Open 'Open test' >action &
client=$!
until ipc invoke && grep -qx default action; do
  kill -0 "$client" || { grep -qx default action; break; }
  sleep 0.05
done
wait "$client"
for page in calendar audio network bluetooth power media system tray windows session settings notifications; do
  ipc panel "$page"
done
ipc clear
ipc toggleDnd
ipc toggleLayout
ipc osd brightness
# Missing system services are expected. Binding and component errors are not.
grep -q 'Configuration Loaded' shell.log
if grep -E '@[^ ]+[.]qml|Failed to load configuration|ReferenceError|TypeError' shell.log; then
  exit 1
else
  [[ $? == 1 ]]
fi
