#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir profiles
select_links() {
    bash "$here/boot-generations.sh" profiles booted selected "${1:-4}"
}
entry() {
    printf '\006\000\000\000' >selected
    printf '%s\0' "$1" | iconv -f UTF-8 -t UTF-16LE >>selected
}
expect() {
    local actual expected
    actual=$(select_links)
    expected=$(printf 'profiles/system-%s-link\n' "$@")
    [[ $actual == "$expected" ]] || { echo "Expected $expected, got $actual" >&2; exit 1; }
}
reject() {
    if select_links "$@" 2>/dev/null; then
        echo 'Unsafe boot generation selection accepted' >&2
        exit 1
    fi
}

# First installation, then repeated switches without booting a new image.
reject
for n in 9 10 18 19 20 21 22 23; do
    mkdir "system-$n"
    ln -s "../system-$n" "profiles/system-$n-link"
    if ((n == 9)); then expect 9; fi
    if ((n == 18)); then
        ln -s system-18 booted
        entry nixos-generation-18-abcd.efi
    fi
    if ((n == 21)); then expect 21 20 19 18; fi
    if ((n == 22)); then expect 22 21 20 18; fi
done
expect 23 22 21 18
reject 1
# Rebuilding the same store path does not give the new EFI entry the old ID.
ln -s ../system-18 profiles/system-24-link
expect 24 23 22 18
ln -sfn system-21 booted
reject
entry nixos-generation-21-cdef.efi
expect 24 23 22 21
entry invalid
reject
rm selected
reject
entry nixos-generation-21-cdef.efi
rm profiles/system-21-link
reject
