#!/usr/bin/env bash
set -euo pipefail
: "${KEYRING_CREDENTIAL:?KEYRING_CREDENTIAL must be set}"

if [[ $EUID != 0 || ! -t 0 ]]; then
    echo 'Run sudo tpm-keyring-enroll in a terminal.' >&2
    exit 1
fi
systemd-analyze condition --quiet 'ConditionSecurity=uefi-secureboot' || {
    echo 'Secure Boot must be enabled before enrollment.' >&2
    exit 1
}
umask 077
ulimit -c 0
name=${KEYRING_CREDENTIAL##*/}
tmp=$(mktemp "${KEYRING_CREDENTIAL}.XXXXXX")
trap 'rm -f "$tmp"' EXIT

# Pin firmware and Secure Boot. PCR 4 changes on each generation, and
# systemd-creds cannot follow the disk's managed PCR policy.
systemd-ask-password -n 'Existing GNOME Default keyring password (must be separate from Linux and 1Password):' |
    systemd-creds encrypt --with-key=host+tpm2 --tpm2-pcrs=0+7 --name="$name" - "$tmp"
size=$(systemd-creds decrypt --newline=no --name="$name" "$tmp" - | wc -c)
if ((size == 0)); then
    echo 'Refusing to enroll an empty password.' >&2
    exit 1
fi
mv -fT "$tmp" "$KEYRING_CREDENTIAL"
echo 'TPM credential saved. Your keyring password has not changed.'
