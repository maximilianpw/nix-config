#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export STATIC_COMPONENTS="$tmp/static" BOOT_COMPONENTS="$tmp/boot"
loaders=630-bootloader.pcrlock.d
mkdir -p "$STATIC_COMPONENTS"/{400-secureboot-separator,500-separator}.pcrlock.d \
    "$BOOT_COMPONENTS"/{240-secureboot-policy,250-firmware-code-early,550-firmware-code-late,620-secureboot-authority,635-lanzaboote}.pcrlock.d \
    "$BOOT_COMPONENTS/$loaders"

early="$BOOT_COMPONENTS/250-firmware-code-early.pcrlock.d/generated.pcrlock"
echo '{"records":[{"pcr":0},{"pcr":4,"id":"262.2"}]}' > "$early"
echo '{"records":[{"pcr":4,"id":"call"}]}' > "$STATIC_COMPONENTS/350-action-efi-application.pcrlock"
echo '{"records":[{"pcr":0},{"pcr":4,"id":"separator"}]}' > "$STATIC_COMPONENTS/500-separator.pcrlock.d/300-0x00000000.pcrlock"
for name in 262.2 263-rc1; do
    printf '{"records":[{"pcr":4,"id":"%s"}]}\n' "$name" > "$BOOT_COMPONENTS/$loaders/$name.pcrlock"
done

# Capture the component view before the wrapper removes it. No TPM access.
bash "$here/framework-pcrlock.sh" bash -ec '
    [[ $2 == --components=* && $3 == --strict=yes ]]
    printf "%s" "${2#*=}" > "$1/path"
    cp -R "${2#*=}" "$1/view"
' _ "$tmp"
[[ ! -e $(cat "$tmp/path") ]]
for name in 262.2 263-rc1; do
    jq -e --arg name "$name" '[.records[].id] == [$name,"call","separator",$name]' \
        "$tmp/view/$loaders/$name.pcrlock" >/dev/null
done
jq -es 'all(.[]; .records == [{"pcr":0}])' "$tmp/view"/{250,500}-*.pcrlock >/dev/null
jq -e '.records[1].id == "262.2"' "$early" >/dev/null
[[ -d $tmp/view/635-lanzaboote.pcrlock.d && -d $tmp/view/400-secureboot-separator.pcrlock.d ]]

if bash "$here/framework-pcrlock.sh" false; then
    echo "Ignored a failed policy prediction" >&2
    exit 1
fi
cp "$BOOT_COMPONENTS/$loaders/262.2.pcrlock" "$BOOT_COMPONENTS/$loaders/261.pcrlock"
if bash "$here/framework-pcrlock.sh" true 2>/dev/null; then
    echo "Accepted more than two loader variants" >&2
    exit 1
fi
rm "$BOOT_COMPONENTS/$loaders/261.pcrlock"

# A normal install with no pending loader upgrade keeps just one version.
rm "$BOOT_COMPONENTS/$loaders/263-rc1.pcrlock"
bash "$here/framework-pcrlock.sh" bash -ec '
    [[ -s ${2#*=}/$1/262.2.pcrlock ]]
' _ "$loaders"

echo '{"records":[]}' > "$BOOT_COMPONENTS/$loaders/262.2.pcrlock"
if bash "$here/framework-pcrlock.sh" true 2>/dev/null; then
    echo "Accepted a malformed loader measurement" >&2
    exit 1
fi
rm "$BOOT_COMPONENTS/$loaders/262.2.pcrlock"
if bash "$here/framework-pcrlock.sh" true 2>/dev/null; then
    echo "Accepted a missing loader measurement" >&2
    exit 1
fi
