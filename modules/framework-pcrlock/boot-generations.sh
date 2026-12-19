#!/usr/bin/env bash
set -euo pipefail

profiles=${1:?profiles directory required}
booted=${2:?booted system path required}
selected=${3:?LoaderEntrySelected path required}
limit=${4:?generation limit required}

fail() {
    echo "Cannot select measured boot generations: $*" >&2
    exit 1
}

# Strict PCR 4 prediction needs the image measured at boot, even after
# several switches. Different generation numbers can point at the same store path.
boot_link=
if [[ -e $booted || -L $booted ]]; then
    # efivarfs prefixes the UTF-16LE entry name with four attribute bytes.
    entry=$(tail -c +5 "$selected" | tr -d '\000') || fail "cannot read LoaderEntrySelected"
    [[ $entry =~ ^nixos-generation-([0-9]+)-[a-z0-9]+\.efi$ ]] || fail "unrecognised boot entry: $entry"
    boot_link=$profiles/system-${BASH_REMATCH[1]}-link
    [[ $boot_link -ef $booted ]] || fail "$boot_link does not match the booted system"
fi

shopt -s nullglob
links=("$profiles"/system-[0-9]*-link)
((${#links[@]})) || fail "no system generations in $profiles"
sorted=$(printf '%s\n' "${links[@]}" | sort -Vr)
mapfile -t links <<<"$sorted"
keep=("${links[@]:0:limit}")
for link in "${keep[@]}"; do
    if [[ $link == "$boot_link" ]]; then boot_link=; fi
done
if [[ -n $boot_link ]]; then
    ((limit > 1)) || fail "no room for both the booted and newest generations"
    keep[limit-1]=$boot_link
fi
printf '%s\n' "${keep[@]}"
