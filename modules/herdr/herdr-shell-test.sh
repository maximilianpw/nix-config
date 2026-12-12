#!/usr/bin/env bash
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$here/herdr-shell.sh"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "herdr-shell test: $*" >&2
  exit 1
}

mkdir -p "$tmp/bin"
cat >"$tmp/bin/herdr" <<'EOF'
#!/usr/bin/env bash
[ "$*" = "workspace get $HERDR_WORKSPACE_ID" ] || exit 1
[ -n "${STUB_LABEL:-}" ] || exit 1
printf '{"result":{"workspace":{"label":"%s"}}}\n' "$STUB_LABEL"
EOF
cat >"$tmp/bin/hostname" <<'EOF'
#!/usr/bin/env bash
echo "$STUB_HOST"
EOF
for tool in fleet fish; do
  printf '#!/usr/bin/env bash\necho "%s $*"\n' "$tool" >"$tmp/bin/$tool"
done
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"

run() {
  env "$@" bash "$script" -l
}

[ "$(run STUB_HOST=harry HERDR_WORKSPACE_ID=w1 STUB_LABEL=kim)" = "fleet shell kim" ] ||
  fail "a kim workspace should open a shell on Kim"
[ "$(run STUB_HOST=harry HERDR_WORKSPACE_ID=w1 STUB_LABEL=nix-config)" = "fish -l" ] ||
  fail "other workspaces should start Fish with Herdr's arguments"
[ "$(run STUB_HOST=kim HERDR_WORKSPACE_ID=w1 STUB_LABEL=kim)" = "fish -l" ] ||
  fail "on Kim itself a kim workspace should start Fish"
[ "$(run STUB_HOST=harry HERDR_WORKSPACE_ID=w1)" = "fish -l" ] ||
  fail "a failed workspace lookup should fall through to Fish"
[ "$(run STUB_HOST=harry HERDR_WORKSPACE_ID=)" = "fish -l" ] ||
  fail "outside Herdr the wrapper should start Fish"

echo "herdr-shell test: ok"
