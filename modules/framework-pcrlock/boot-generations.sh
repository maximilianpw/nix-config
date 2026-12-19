#!/usr/bin/env bash
set -euo pipefail
: "${BOOT_COMPONENTS:?BOOT_COMPONENTS must be set}"

profiles=${1:?profiles directory required}
booted=${2:?booted system path required}
selected=${3:?LoaderEntrySelected path required}
limit=${4:?generation limit required}

fail() {
    echo "Cannot select measured boot generations: $*" >&2
    exit 1
}

shopt -s nullglob
links=("$profiles"/system-[0-9]*-link)
((${#links[@]})) || fail "no system generations in $profiles"
sorted=$(printf '%s\n' "${links[@]}" | sort -Vr)
mapfile -t links <<<"$sorted"
declare -A keep=(["${links[0]}"]=1)

if [[ -e $booted || -L $booted ]]; then
    # efivarfs prefixes the UTF-16LE entry name with four attribute bytes.
    entry=$(tail -c +5 "$selected" | tr -d '\000') || fail "cannot read LoaderEntrySelected"
    [[ $entry =~ ^nixos-generation-([0-9]+)-[a-z0-9]+\.efi$ ]] || fail "unrecognised boot entry: $entry"
    generation=${BASH_REMATCH[1]}
    efi_link=$profiles/system-$generation-link
    [[ -e $efi_link ]] || fail "missing EFI generation: $efi_link"
    keep["$efi_link"]=1

    # After hibernation EFI names the resume image, but /run still names the
    # original boot. Pin both. Only installed images disambiguate generations
    # that share a store path; a later rebuild can have a different EFI ID.
    if [[ ! $efi_link -ef $booted ]]; then
        images=$BOOT_COMPONENTS/635-lanzaboote.pcrlock.d
        [[ -s $images/$generation.pcrlock ]] || fail "no measurement for $efi_link"
        matches=()
        for link in "${links[@]}"; do
            [[ $link -ef $booted ]] || continue
            id=${link##*/system-}
            if [[ -s $images/${id%-link}.pcrlock ]]; then matches+=("$link"); fi
        done
        ((${#matches[@]} == 1)) || fail "expected one measured generation matching $booted, found ${#matches[@]}"
        keep["${matches[0]}"]=1
    fi
fi

((${#keep[@]} <= limit)) || fail "no room for the newest and measured generations"
for link in "${links[@]}"; do
    if ((${#keep[@]} < limit)); then keep["$link"]=1; fi
    if [[ -v keep[$link] ]]; then printf '%s\n' "$link"; fi
done
