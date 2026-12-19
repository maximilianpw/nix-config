#!/usr/bin/env bash
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
run="$here/build-regression-checks.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export PATH="$tmp:$PATH" BUILDS="$tmp/builds"

cat >"$tmp/nix" <<'EOF'
#!/bin/sh
case $1 in
  eval) printf '%s\n' alpha-regression beta-regression ;;
  build)
    printf '%s\n' "$*" >>"$BUILDS"
    [ "$3" != "${FAIL_CHECK:-}" ]
    ;;
  *) exit 99 ;;
esac
EOF
chmod +x "$tmp/nix"

first=.#checks.x86_64-linux.alpha-regression
second=.#checks.x86_64-linux.beta-regression
"$run"
diff -u <(echo "build --no-link $first $second") "$BUILDS"

: >"$BUILDS"
"$run" --serial
diff -u <(printf 'build --no-link %s\n' "$first" "$second") "$BUILDS"

: >"$BUILDS"
if FAIL_CHECK=$first "$run" --serial; then
  echo 'A failed regression must fail the workflow' >&2
  exit 1
fi
diff -u <(echo "build --no-link $first") "$BUILDS"
