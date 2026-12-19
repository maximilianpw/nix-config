#!/usr/bin/env bash
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export NIX_CONFIG_STATE_DIR="$tmp" TEST_PROMPT="$tmp/prompt"
export PATH="$repo/scripts/bin:$tmp:$PATH"
log="$tmp/rebuild.log"

cat > "$tmp/pi" <<'EOF'
#!/usr/bin/env bash
set -eu
[[ $# == 1 ]]
printf '%s\n' "$PWD" "$1" > "$TEST_PROMPT"
EOF
chmod +x "$tmp/pi"
cd "$tmp"

expect_refusal() {
    if plsfix 2> "$tmp/err"; then
        echo 'plsfix unexpectedly succeeded' >&2
        exit 1
    fi
    grep -Fq "$1" "$tmp/err"
    [[ ! -e $TEST_PROMPT ]]
}
expect_refusal 'no rebuild log'
printf 'build complete\n' > "$log"
expect_refusal 'no rebuild error'
printf 'Rebuild (boot) of harry from /other at noon\nerror: wrong checkout\n' > "$log"
expect_refusal 'different checkout'

printf 'Rebuild (switch) of harry from %s at noon\n' "$repo" > "$log"
cat >> "$log" <<'EOF'
progress
error: Cannot build 'foo.drv'.
       Reason: failed with $status.
Error: nh trailer
EOF
plsfix
[[ $(head -n 1 "$TEST_PROMPT") == "$repo" ]]
grep -q '^Please fix the build' "$TEST_PROMPT"
diff -u <(tail -n 2 "$TEST_PROMPT") - <<'EOF'
error: Cannot build 'foo.drv'.
       Reason: failed with $status.
EOF

printf 'Failed to install bootloader\nError: Adding configuration to bootloader\n' > "$log"
make --no-print-directory -C "$repo" plsfix
grep -Fxq 'Failed to install bootloader' "$TEST_PROMPT"
grep -Fxq 'Error: Adding configuration to bootloader' "$TEST_PROMPT"

echo 'plsfix tests passed'
