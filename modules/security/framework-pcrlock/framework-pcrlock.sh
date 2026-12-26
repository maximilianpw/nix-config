#!/usr/bin/env bash
set -euo pipefail
: "${STATIC_COMPONENTS:?STATIC_COMPONENTS must be set}"
: "${BOOT_COMPONENTS:?BOOT_COMPONENTS must be set}"

components=$(mktemp -d)
trap 'rm -rf "$components"' EXIT

# Leave the originals intact: firmware measurements are regenerated at boot
# and Lanzaboote keeps the installed and booted loaders by systemd version.
early="$BOOT_COMPONENTS/250-firmware-code-early.pcrlock.d/generated.pcrlock"
action="$STATIC_COMPONENTS/350-action-efi-application.pcrlock"
separator="$STATIC_COMPONENTS/500-separator.pcrlock.d/300-0x00000000.pcrlock"
loaders=630-bootloader.pcrlock.d
for dir in 240-secureboot-policy 550-firmware-code-late 620-secureboot-authority 635-lanzaboote; do
    ln -s "$BOOT_COMPONENTS/$dir.pcrlock.d" "$components/"
done
ln -s "$STATIC_COMPONENTS/400-secureboot-separator.pcrlock.d" "$components/"

# systemd 262 matches each component from the start of the log. Put both
# occurrences in one ordered variant so the second cannot match the first.
# Use the same loader at both ends, including when predicting the next boot.
jq -e '
    if ([.records[] | select(.pcr == 4)] | length) != 1 then error("expected one early bootloader measurement") end
    | .records |= map(select(.pcr != 4))
' "$early" > "$components/250-firmware-code-early.pcrlock"
jq -e '.records |= map(select(.pcr != 4))' "$separator" > "$components/500-separator.pcrlock"
mkdir "$components/$loaders"
shopt -s nullglob
measurements=("$BOOT_COMPONENTS/$loaders"/[0-9]*.pcrlock)
if ((${#measurements[@]} < 1 || ${#measurements[@]} > 2)); then
    echo "Expected one or two versioned bootloader measurements in $BOOT_COMPONENTS/$loaders, found ${#measurements[@]}" >&2
    exit 1
fi
for loader in "${measurements[@]}"; do
    jq -es '
        def pcr4: .records | map(select(.pcr == 4))
            | if length == 1 then . else error("expected one PCR 4 record") end;
        map(pcr4) | {records: (.[0] + .[1] + .[2] + .[0])}
    ' "$loader" "$action" "$separator" > "$components/$loaders/${loader##*/}"
done

"$@" --components="$components" --strict=yes
