#!/usr/bin/env bash
set -euo pipefail

script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
script="$script_dir/focus-or-launch.sh"

jq_bin=$(command -v jq || true)
if [[ -z $jq_bin ]]; then
  echo "jq not on PATH; run inside 'nix develop'" >&2
  exit 1
fi

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
mkdir -p "$tmpdir/bin"

cat >"$tmpdir/bin/hyprctl" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

case "${1:-}" in
  clients)
    if [[ ${2:-} != "-j" ]]; then
      echo "unexpected hyprctl clients args: $*" >&2
      exit 99
    fi
    if [[ ${TEST_CLIENTS_FAIL:-0} == "1" ]]; then
      echo "hyprctl ipc failure" >&2
      exit 1
    fi
    cat "$TEST_CLIENTS_JSON"
    ;;
  eval)
    printf '%s\n' "${2:-}" >>"$TEST_EVAL_LOG"
    ;;
  *)
    echo "unexpected hyprctl invocation: $*" >&2
    exit 99
    ;;
esac
EOF
chmod +x "$tmpdir/bin/hyprctl"

cat >"$tmpdir/bin/fake-app" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >>"$TEST_LAUNCH_LOG"
EOF
chmod +x "$tmpdir/bin/fake-app"

export PATH="$tmpdir/bin:$PATH"
export TEST_CLIENTS_JSON="$tmpdir/clients.json"
export TEST_EVAL_LOG="$tmpdir/eval.log"
export TEST_LAUNCH_LOG="$tmpdir/launch.log"

cat >"$TEST_CLIENTS_JSON" <<'EOF'
[
  {"class": "com.mitchellh.ghostty", "address": "0x55a1b2c3d4e5"},
  {"class": "weird\"class\\name", "address": "0x55a1b2c3d4f6"},
  {"class": "1Password", "address": "0x55a1b2c3d500"}
]
EOF

# 1. Existing window class focuses by exact address selector and does not launch.
: >"$TEST_EVAL_LOG"
: >"$TEST_LAUNCH_LOG"
FOCUS_OR_LAUNCH_JQ="$jq_bin" bash "$script" "com.mitchellh.ghostty" fake-app --should-not-run
diff -u <(printf '%s\n' 'hl.dispatch(hl.dsp.focus({ window = "address:0x55a1b2c3d4e5" }))') "$TEST_EVAL_LOG"
if [[ -s $TEST_LAUNCH_LOG ]]; then
  echo "expected launch command not to run when window exists" >&2
  exit 1
fi

# 2. Class names containing regex/quote characters match literally and focus by address.
: >"$TEST_EVAL_LOG"
: >"$TEST_LAUNCH_LOG"
FOCUS_OR_LAUNCH_JQ="$jq_bin" bash "$script" 'weird"class\name' fake-app --should-not-run
diff -u <(printf '%s\n' 'hl.dispatch(hl.dsp.focus({ window = "address:0x55a1b2c3d4f6" }))') "$TEST_EVAL_LOG"
if [[ -s $TEST_LAUNCH_LOG ]]; then
  echo "expected launch command not to run for special-char class" >&2
  exit 1
fi

# 3. Matching is case-insensitive (e.g., 1password matches 1Password).
: >"$TEST_EVAL_LOG"
: >"$TEST_LAUNCH_LOG"
FOCUS_OR_LAUNCH_JQ="$jq_bin" bash "$script" "1password" fake-app --should-not-run
diff -u <(printf '%s\n' 'hl.dispatch(hl.dsp.focus({ window = "address:0x55a1b2c3d500" }))') "$TEST_EVAL_LOG"
if [[ -s $TEST_LAUNCH_LOG ]]; then
  echo "expected launch command not to run for case-insensitive class match" >&2
  exit 1
fi

# 4. Missing window class execs the launch command with its arguments.
: >"$TEST_EVAL_LOG"
: >"$TEST_LAUNCH_LOG"
FOCUS_OR_LAUNCH_JQ="$jq_bin" bash "$script" "discord" fake-app --silent --profile work
if [[ -s $TEST_EVAL_LOG ]]; then
  echo "expected hyprctl eval not to run when window is missing" >&2
  exit 1
fi
diff -u <(printf '%s\n' '--silent --profile work') "$TEST_LAUNCH_LOG"

# 5. Failed hyprctl IPC query propagates failure and does not launch a duplicate app.
: >"$TEST_EVAL_LOG"
: >"$TEST_LAUNCH_LOG"
if TEST_CLIENTS_FAIL=1 FOCUS_OR_LAUNCH_JQ="$jq_bin" bash "$script" "discord" fake-app --should-not-run 2>/dev/null; then
  echo "expected failure when hyprctl clients fails" >&2
  exit 1
fi
if [[ -s $TEST_LAUNCH_LOG ]]; then
  echo "expected launch command not to run when hyprctl clients fails" >&2
  exit 1
fi

# 6. Malformed JSON propagates failure and does not launch a duplicate app.
: >"$TEST_EVAL_LOG"
: >"$TEST_LAUNCH_LOG"
printf 'not-valid-json\n' >"$TEST_CLIENTS_JSON"
if FOCUS_OR_LAUNCH_JQ="$jq_bin" bash "$script" "discord" fake-app --should-not-run 2>/dev/null; then
  echo "expected failure on malformed clients JSON" >&2
  exit 1
fi
if [[ -s $TEST_LAUNCH_LOG ]]; then
  echo "expected launch command not to run on malformed JSON" >&2
  exit 1
fi

# 7. Empty or non-array response propagates failure and does not launch a duplicate app.
: >"$TEST_EVAL_LOG"
: >"$TEST_LAUNCH_LOG"
: >"$TEST_CLIENTS_JSON"
if FOCUS_OR_LAUNCH_JQ="$jq_bin" bash "$script" "discord" fake-app --should-not-run 2>/dev/null; then
  echo "expected failure on empty clients response" >&2
  exit 1
fi
if [[ -s $TEST_LAUNCH_LOG ]]; then
  echo "expected launch command not to run on empty clients response" >&2
  exit 1
fi

printf '{}\n' >"$TEST_CLIENTS_JSON"
if FOCUS_OR_LAUNCH_JQ="$jq_bin" bash "$script" "discord" fake-app --should-not-run 2>/dev/null; then
  echo "expected failure on non-array clients JSON" >&2
  exit 1
fi
if [[ -s $TEST_LAUNCH_LOG ]]; then
  echo "expected launch command not to run on non-array clients JSON" >&2
  exit 1
fi

# 8. Missing FOCUS_OR_LAUNCH_JQ fails fast with a clear error.
if (unset FOCUS_OR_LAUNCH_JQ; bash "$script" "1password" fake-app) 2>"$tmpdir/err"; then
  echo "expected failure when FOCUS_OR_LAUNCH_JQ is unset" >&2
  exit 1
fi
grep -Fq "FOCUS_OR_LAUNCH_JQ must be set" "$tmpdir/err"

echo "focus-or-launch tests passed"
