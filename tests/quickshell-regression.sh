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
if ! qs -p "$HOME/.config/quickshell/interactions.qml" >interactions.log 2>&1 ||
  ! grep -q 'Interaction checks passed' interactions.log; then
  cat interactions.log
  exit 1
fi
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
ipc panel shortcuts
until [[ -f shortcuts-listed ]]; do sleep 0.05; done
# Only the local activity indicator runs before opening Fleet.
until [[ -f fleet-agents ]]; do sleep 0.05; done
[[ ! -f fleet-list && ! -f fleet-pick && ! -f sessions-listed ]]
ipc panel fleet
until [[ -f fleet-list && -f fleet-pick && -f sessions-listed ]]; do sleep 0.05; done
ipc screenshot "$HOME/.config/quickshell/desktop/wallpapers/futuristic-journey-simon-stalenhag.jpg"
ipc panel system
sleep 1.2 # Exercise the first CPU/network deltas.
notify-send -t 0 -a Mail 'First message' 'One'
notify-send -t 0 -a Mail 'Second message' 'Two'
for page in calendar timer audio network bluetooth power media overview tray windows session notifications; do
  ipc panel "$page"
done
sleep 0.4 # Render both the live group and expired history before clearing.
ipc clear
ipc toggleDnd
ipc osd volume
ipc osd microphone
ipc osd brightness
sleep 0.3
# Missing system services are expected. Binding and component errors are not.
grep -q 'Configuration Loaded' shell.log
if grep -E '@[^ ]+[.]qml|Failed to load configuration|ReferenceError|TypeError' shell.log; then
  exit 1
else
  [[ $? == 1 ]]
fi
