#!/usr/bin/env bash
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

sha=a982b4a76bfeb1f8cb440c393cdc8da482d60a5781db6dc75d199721e646a716
sri=sha256-qYK0p2v+sfjLRAw5PNyNpILWCleB223HXRmXIeZGpxY=

manifest() {
  local artifact=$1 version=$2
  shift 2
  mkdir -p "$tmp/service/release/deadbolt/$artifact"
  jq -n --arg artifact "$artifact" --arg version "$version" --arg sha "$sha" '
    {app: "deadbolt", $artifact, channel: "dev", release: {$version, targets: (
      $ARGS.positional | map({(.): {url: "/release/deadbolt/files/\($sha)/\(.).tar.gz", sha256: $sha}}) | add
    )}}' --args "$@" >"$tmp/service/release/deadbolt/$artifact/dev.json"
}

manifest cli 0.0.0-dev-9 linux-x64 linux-arm64
manifest desktop 0.0.0-dev-9 macos-arm64
manifest extension 0.0.0-dev-9 chromium

export DEADBOLT_RELEASE_URL="file://$tmp/service"
export DEADBOLT_PIN_FILE="$tmp/pin.json"

bash "$here/update-deadbolt.sh" >"$tmp/out"
grep -Fq 'Updated deadbolt from none to 0.0.0-dev-9' "$tmp/out"
jq -e --arg sri "$sri" --arg sha "$sha" --arg base "$DEADBOLT_RELEASE_URL" '
  .version == "0.0.0-dev-9"
  and (.sources | keys) == ["aarch64-darwin", "aarch64-linux", "x86_64-linux"]
  and .sources["aarch64-darwin"].url == "\($base)/release/deadbolt/files/\($sha)/macos-arm64.tar.gz"
  and ([.sources[], .extension] | all(.hash == $sri))
' "$DEADBOLT_PIN_FILE" >/dev/null

bash "$here/update-deadbolt.sh" | grep -Fq 'already at 0.0.0-dev-9'

# A release caught mid-publish must leave the pin alone.
cp "$DEADBOLT_PIN_FILE" "$tmp/before.json"
manifest extension 0.0.0-dev-10 chromium
if bash "$here/update-deadbolt.sh" 2>"$tmp/err"; then
  echo 'disagreeing manifests unexpectedly updated the pin' >&2
  exit 1
fi
grep -Fq 'manifests disagree' "$tmp/err"
cmp -s "$tmp/before.json" "$DEADBOLT_PIN_FILE"

echo "deadbolt updater tests passed"
