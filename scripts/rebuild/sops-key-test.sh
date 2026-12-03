#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

# shellcheck source=scripts/rebuild/lib/sops-key.sh
source "$here/lib/sops-key.sh"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
key="$tmpdir/key.txt"
printf '%s\n' 'test identity' >"$key"
chmod 600 "$key"
metadata=$(sops_key_metadata "$key")
IFS=: read -r uid gid _mode <<<"$metadata"
validate_sops_key "$key" "$uid" "$gid"

chmod 644 "$key"
if validate_sops_key "$key" "$uid" "$gid"; then
    echo "FAIL: permissive key mode was accepted" >&2
    exit 1
fi

rm -f "$key"
mkdir "$key"
if validate_sops_key "$key" "$uid" "$gid"; then
    echo "FAIL: directory was accepted as a key" >&2
    exit 1
fi

rmdir "$key"
printf '%s\n' 'test identity' >"$tmpdir/target"
chmod 600 "$tmpdir/target"
ln -s "$tmpdir/target" "$key"
if validate_sops_key "$key" "$uid" "$gid"; then
    echo "FAIL: symlink was accepted as a key" >&2
    exit 1
fi

command -v sops >/dev/null && command -v age-keygen >/dev/null ||
    { echo "sops and age-keygen are not on PATH; run inside 'nix develop'" >&2; exit 1; }
rm -f "$key" "$tmpdir/target"
age-keygen -pq -o "$tmpdir/pq.txt" 2>/dev/null
age-keygen -o "$tmpdir/classical.txt" 2>/dev/null
printf 'password: hunter2\n' >"$tmpdir/secrets.yaml"
# Run from the scratch directory so the repository's .sops.yaml is not used.
(cd "$tmpdir" && env -i HOME=/var/empty "$(command -v sops)" encrypt \
    --age "$(age-keygen -y "$tmpdir/pq.txt")" -i secrets.yaml)
sops_bin=$(command -v sops)
sops_key_decrypts "$tmpdir/pq.txt" "$tmpdir/secrets.yaml" "$sops_bin"
if sops_key_decrypts "$tmpdir/classical.txt" "$tmpdir/secrets.yaml" "$sops_bin"; then
    echo "FAIL: a key that is not a recipient was accepted" >&2
    exit 1
fi
if sops_key_decrypts "$tmpdir/missing.txt" "$tmpdir/secrets.yaml" "$sops_bin"; then
    echo "FAIL: a missing key file was accepted" >&2
    exit 1
fi

echo "sops key tests passed"
