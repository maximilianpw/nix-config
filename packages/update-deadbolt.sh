#!/usr/bin/env nix-shell
#!nix-shell -i bash -p curl jq nix
# shellcheck shell=bash
# Pins deadbolt's dev channel (there is no stable release yet) from the
# Anomaly release service. Its file URLs are content-addressed, and the
# manifests carry each file's SHA-256, so nothing is downloaded here.

set -euo pipefail

release_url="${DEADBOLT_RELEASE_URL:-https://anoma.ly}"
pin_file="${DEADBOLT_PIN_FILE:-$(git rev-parse --show-toplevel)/packages/deadbolt-release.json}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

for artifact in cli desktop extension; do
  curl --fail --silent --show-error -o "$tmp/$artifact.json" \
    "$release_url/release/deadbolt/$artifact/dev.json"
  jq -e --arg artifact "$artifact" \
    '.app == "deadbolt" and .artifact == $artifact and .channel == "dev"' \
    "$tmp/$artifact.json" >/dev/null || {
    echo "$artifact/dev.json is not deadbolt's dev $artifact manifest" >&2
    exit 1
  }
done

versions=$(jq -rs 'map(.release.version) | unique | join(" ")' "$tmp"/{cli,desktop,extension}.json)
if [[ $versions == *" "* ]]; then
  echo "deadbolt's dev manifests disagree ($versions); a release is mid-publish, try later" >&2
  exit 1
fi

source_json() {
  local target
  target=$(jq -ce --arg t "$2" '.release.targets[$t] // empty' "$tmp/$1.json") || {
    echo "the $1 manifest has no $2 target" >&2
    exit 1
  }
  jq -c --arg base "$release_url" \
    --arg hash "$(nix hash convert --hash-algo sha256 --to sri "$(jq -r .sha256 <<<"$target")")" \
    '{url: ($base + .url), $hash}' <<<"$target"
}

jq -n --arg version "$versions" \
  --argjson x86_64_linux "$(source_json cli linux-x64)" \
  --argjson aarch64_linux "$(source_json cli linux-arm64)" \
  --argjson aarch64_darwin "$(source_json desktop macos-arm64)" \
  --argjson extension "$(source_json extension chromium)" \
  '{
    $version,
    sources: {
      "x86_64-linux": $x86_64_linux,
      "aarch64-linux": $aarch64_linux,
      "aarch64-darwin": $aarch64_darwin
    },
    $extension
  }' >"$tmp/pin.json"
jq -e '[.sources[], .extension] | all(.hash | test("^sha256-[A-Za-z0-9+/]{43}=$"))' "$tmp/pin.json" >/dev/null || {
  echo "deadbolt: could not convert every manifest SHA-256 to an SRI hash" >&2
  exit 1
}

previous=$(jq -r '.version // "none"' "$pin_file" 2>/dev/null || echo none)
mv "$tmp/pin.json" "$pin_file"
if [[ $previous == "$versions" ]]; then
  echo "deadbolt is already at $versions"
else
  echo "Updated deadbolt from $previous to $versions"
fi
