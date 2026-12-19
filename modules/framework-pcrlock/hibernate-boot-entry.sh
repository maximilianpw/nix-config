#!/usr/bin/env bash
set -euo pipefail
: "${BOOTCTL:?BOOTCTL must be set}"
: "${ONESHOT:?ONESHOT must be set}"
: "${PIN_MARKER:?PIN_MARKER must be set}"

# $2 is suspend-then-hibernate for both legs. Only touch EFI when actually
# writing a hibernation image, not during suspend or fallback to suspend.
case ${SYSTEMD_SLEEP_ACTION:-} in
    hibernate|hybrid-sleep) ;;
    *) exit 0 ;;
esac

case $1 in
    pre)
        if [[ -e $ONESHOT ]]; then
            echo 'Leaving existing one-shot boot entry in place; resume may use another generation' >&2
            exit 0
        fi
        # A removed entry can still appear in the firmware's cached list.
        if ! "$BOOTCTL" list --json=short | jq -e 'any(.[]; .isSelected and .type == "type2")' >/dev/null; then
            echo 'Cannot pin the booted entry for hibernation; check the ESP and reboot' >&2
            exit 1
        fi
        "$BOOTCTL" set-oneshot @current
        touch "$PIN_MARKER"
        ;;
    post)
        # systemd-boot consumes the pin on resume. A failed hibernation or
        # hybrid wake without a reboot leaves it behind.
        [[ -e $PIN_MARKER ]] || exit 0
        if [[ -e $ONESHOT ]]; then "$BOOTCTL" set-oneshot ""; fi
        rm -f "$PIN_MARKER"
        ;;
esac
