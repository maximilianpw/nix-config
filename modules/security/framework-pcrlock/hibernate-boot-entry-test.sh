#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export ONESHOT="$tmp/oneshot" PIN_MARKER="$tmp/pinned"
export entries='[{"type":"type2","isSelected":true}]'
export BOOTCTL=fake_bootctl

fake_bootctl() {
    case $1 in
        list) printf '%s\n' "$entries" ;;
        set-oneshot)
            case $2 in
                @current) echo current > "$ONESHOT" ;;
                '') rm "$ONESHOT" ;;
                *) return 1 ;;
            esac
            ;;
        *) return 1 ;;
    esac
}
export -f fake_bootctl
hook() {
    SYSTEMD_SLEEP_ACTION=$1 bash "$here/hibernate-boot-entry.sh" "$2" "${3:-$1}"
}

hook suspend pre suspend-then-hibernate
[[ ! -e $ONESHOT ]]
hook hibernate pre suspend-then-hibernate
[[ $(<"$ONESHOT") == current ]]
rm "$ONESHOT" # Consumed by systemd-boot on resume.
hook hibernate post suspend-then-hibernate
[[ ! -e $PIN_MARKER ]]

for action in hibernate hybrid-sleep; do
    hook "$action" pre
    [[ $(<"$ONESHOT") == current ]]
    hook "$action" post
    [[ ! -e $ONESHOT && ! -e $PIN_MARKER ]]
done

echo other > "$ONESHOT"
hook hibernate pre 2>/dev/null
hook hibernate post
[[ $(<"$ONESHOT") == other ]]
rm "$ONESHOT"
entries='[{"type":"loader","isSelected":true},{"type":"type2","isSelected":false}]'
if hook hibernate pre 2>/dev/null; then
    echo 'Accepted an entry no longer installed on the ESP' >&2
    exit 1
fi
[[ ! -e $ONESHOT && ! -e $PIN_MARKER ]]
