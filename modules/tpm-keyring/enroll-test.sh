#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
box=$(mktemp -d)
trap 'rm -rf "$box"' EXIT
export KEYRING_CREDENTIAL="$box/test-keyring"
# Exercise enrollment unprivileged without a terminal, TPM or live keyring.
script=$(<"$here/enroll.sh")
# shellcheck disable=SC2016
printf '%s\n' "${script/'[[ $EUID != 0 || ! -t 0 ]]'/false}" > "$box/enroll"
export scenario=success
systemd-analyze() {
    [[ $* == 'condition --quiet ConditionSecurity=uefi-secureboot' && $scenario != insecure ]]
}
systemd-ask-password() {
    [[ $1 == -n && $scenario != cancel ]] || return 1
    printf fixture
}
systemd-creds() {
    case $1 in
        encrypt)
            [[ $* == "encrypt --with-key=host+tpm2 --tpm2-pcrs=0+7 --name=test-keyring - $6" ]] || return 1
            [[ $(wc -c) -eq 7 ]] || return 1
            printf sealed > "$6"
            [[ $scenario != encrypt-failed ]]
            ;;
        decrypt)
            [[ $* == "decrypt --newline=no --name=test-keyring $4 -" && $(<"$4") == sealed ]] || return 1
            [[ $scenario != decrypt-failed ]] || return 1
            if [[ $scenario != empty ]]; then printf fixture; fi
            ;;
        *) exit 1 ;;
    esac
}
export -f systemd-analyze systemd-ask-password systemd-creds
printf previous > "$KEYRING_CREDENTIAL"
for failure in insecure cancel encrypt-failed decrypt-failed empty; do
    if scenario=$failure bash "$box/enroll" > "$box/log" 2>&1; then
        echo "Enrollment unexpectedly succeeded: $failure" >&2
        exit 1
    fi
    [[ $(<"$KEYRING_CREDENTIAL") == previous ]]
    if compgen -G "$KEYRING_CREDENTIAL.*" >/dev/null || grep -q fixture "$box/log"; then exit 1; fi
done
bash "$box/enroll" > "$box/log" 2>&1
[[ $(<"$KEYRING_CREDENTIAL") == sealed ]]
! grep -q fixture "$box/log"
