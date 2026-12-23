#!/usr/bin/env bash
set -euo pipefail

# Only collect details when the menu opens;
# NetworkManager clients own authentication, including prompting for secrets.
show_details() {
  nmcli -f GENERAL.DEVICE,GENERAL.STATE,GENERAL.CONNECTION,IP4.ADDRESS,IP4.GATEWAY,IP4.DNS device show |
    vicinae dmenu --placeholder 'Network details' --no-footer --no-quick-look >/dev/null || true
}

copy() {
  [[ -n $1 ]] || return 1
  printf '%s' "$1" | wl-copy
  notify-send -a Network "Copied $2"
}

case "${1:-menu}" in
  editor) exec nm-connection-editor ;;
  details) show_details; exit ;;
  menu) ;;
  *) echo 'usage: network [menu|details|editor]' >&2; exit 2 ;;
esac

route=$(ip -j -4 route get 1.1.1.1 2>/dev/null) || route='[]'
address=$(jq -r '.[0].prefsrc // empty' <<<"$route")
gateway=$(jq -r '.[0].gateway // empty' <<<"$route")
options=('Wi-Fi manager' 'Connection editor' 'Connection details')
[[ -z $address ]] || options+=('Copy IP address')
[[ -z $gateway ]] || options+=('Copy gateway')
options+=('Run speed test')
choice=$(printf '%s\n' "${options[@]}" | vicinae dmenu --placeholder Network) || exit 0
case "$choice" in
  'Wi-Fi manager') exec tui-popup wifitui ;;
  'Connection editor') exec nm-connection-editor ;;
  'Connection details') show_details ;;
  'Copy IP address') copy "$address" 'IP address' ;;
  'Copy gateway') copy "$gateway" gateway ;;
  'Run speed test') exec ghostty --wait-after-command=true -e librespeed-cli ;;
esac
