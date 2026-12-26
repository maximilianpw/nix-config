#!/usr/bin/env bash
# NixOS/Darwin rebuild script, auto-detecting host and platform.
# Delegate switch and boot to nh (nix helper). This script keeps the
# repo-specific parts: host mapping, preflight guards, /etc/nixos symlink
# upkeep, the change summary, post-switch checks, and the log.
#
# Usage: nixos-rebuild.sh [config-dir] [switch|boot]
set -euo pipefail

# Configuration
auto_username=$(whoami)
CANONICAL_CONFIG_DIR="$HOME/nix-config"
CONFIG_DIR="${1:-$CANONICAL_CONFIG_DIR}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

info() { echo -e "${BLUE}[INFO]${NC} $1"; }
warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }
success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }

action=${2-switch}
if [[ $# -gt 2 || ( "$action" != switch && "$action" != boot ) ]]; then
    error "Usage: nixos-rebuild.sh [config-dir] [switch|boot]"
    exit 2
fi

if [[ ! -d "$CONFIG_DIR" ]]; then
    error "Config directory not found: $CONFIG_DIR"
    exit 1
fi
CONFIG_DIR=$(cd "$CONFIG_DIR" && pwd -P)
if [[ -d "$CANONICAL_CONFIG_DIR" ]]; then
    CANONICAL_CONFIG_DIR=$(cd "$CANONICAL_CONFIG_DIR" && pwd -P)
fi

# nh is installed by this very config, so the first rebuild on a fresh
# machine won't have it on PATH yet - fall back to running it from nixpkgs.
if command -v nh >/dev/null 2>&1; then
    NH=(nh)
else
    warn "nh not on PATH yet (first rebuild?); using 'nix run nixpkgs#nh'"
    NH=(nix run nixpkgs#nh --)
fi

# Platform + host detection (login -> flake config mapping) is shared with
# bootstrap.sh; the map lives in scripts/rebuild/lib/host-detect.sh.
# shellcheck source=lib/host-detect.sh
source "$SCRIPT_DIR/lib/host-detect.sh"
detect_host
if [[ "$action" == boot ]] && { [[ "$PLATFORM" != nixos || "$HOSTNAME" == cuno ]] || detect_wsl; }; then
    error "Boot requires native NixOS. Use make rebuild to switch on Darwin or WSL."
    exit 1
fi

# Track only this rebuild root and its descendants. Make targets inspect or
# stop this state instead of regex-matching unrelated Nix processes.
# shellcheck source=lib/rebuild-state.sh
source "$SCRIPT_DIR/lib/rebuild-state.sh"
# shellcheck source=lib/rebuild-log.sh
source "$SCRIPT_DIR/lib/rebuild-log.sh"
register_rebuild_process
# Outside the checkout, so it neither enters the flake source nor Git. It holds
# raw terminal output while the rebuild runs so `tail -f` renders it; the exit
# trap rewrites it without nom's progress frames.
LOG_FILE="$REBUILD_STATE_DIR/rebuild.log"
CONFIG_SNAPSHOT_DIR=""
cleanup() {
    if [[ -f "$LOG_FILE" ]] && clean_rebuild_log < "$LOG_FILE" > "$LOG_FILE.tmp"; then
        mv "$LOG_FILE.tmp" "$LOG_FILE"
    fi
    remove_rebuild_state
    [[ -z "$CONFIG_SNAPSHOT_DIR" ]] || rm -rf "$CONFIG_SNAPSHOT_DIR"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Evaluate a .gitignore-aware snapshot of the checkout (see host-detect.sh).
prepare_config_source "$CONFIG_DIR"
FLAKE_REF=$(config_flake_ref "$CONFIG_SOURCE_DIR")
if ! validate_host_configuration "$CONFIG_DIR" "$FLAKE_REF"; then
    error "Refusing to rebuild an unknown or platform-incompatible host"
    exit 1
fi

if [[ "$PLATFORM" == "darwin" ]]; then
    # Determinate Nix writes `lazy-trees = true` into /etc/nix/nix.conf.
    # nix-output-monitor links against upstream libnix, which does not know
    # that Determinate-specific setting and warns during Darwin builds.
    NH_REBUILD=("${NH[@]}" darwin switch --no-rom)
else
    NH_REBUILD=("${NH[@]}" os "$action")
    if [[ "$HOSTNAME" == "cuno" ]]; then
        info "WSL environment detected, using cuno config"
    fi
fi

info "Detected user: $auto_username"
info "Selected host: $HOSTNAME"
info "Platform: $PLATFORM"
info "Config: $CONFIG_DIR"
if [[ "$CONFIG_DIR" != "$CANONICAL_CONFIG_DIR" ]]; then
    warn "Rebuilding from a checkout other than $CANONICAL_CONFIG_DIR; /etc/nixos is left alone."
fi

# Lockout guard: on full NixOS the user password comes from a sops secret
# (modules/security/user-account/sops-password.nix, neededForUsers), so switching without the age key
# leaves the user with no password. Validate the privileged file itself with
# sudo, including type, ownership, mode, readability, and symlink refusal.
if [[ "$PLATFORM" == "nixos" && "$HOSTNAME" != "cuno" && "${SKIP_SOPS_CHECK:-0}" != "1" ]]; then
    # shellcheck source=lib/sops-key.sh
    source "$SCRIPT_DIR/lib/sops-key.sh"
    export SOPS_KEY_USE_SUDO=1
    if ! validate_sops_key /var/lib/sops-nix/key.txt 0 0; then
        error "The sops age key is absent or not a root-owned 0600 regular file."
        error "Rebuilding now would"
        error "leave user '$auto_username' with NO password (lockout)."
        echo ""
        echo "Retrieve the key from 1Password (item: 'sops nixos pq') and place it there;"
        echo "see secrets/README.md ('Setting up a New NixOS Machine') for the commands."
        echo "Set SKIP_SOPS_CHECK=1 to bypass this check - NOT recommended."
        exit 1
    fi
    # PATH may resolve to a Mise shim that cannot start under sudo env -i.
    if ! sops_package=$(nix build --no-link --print-out-paths "$FLAKE_REF#nixosConfigurations.${HOSTNAME}.pkgs.sops") ||
        [[ ! -x "$sops_package/bin/sops" ]]; then
        error "Cannot run the pinned SOPS package. Refusing to rebuild without the password check."
        exit 1
    fi
    if ! sops_key_decrypts /var/lib/sops-nix/key.txt "$CONFIG_SOURCE_DIR/secrets/secrets.yaml" "$sops_package/bin/sops"; then
        error "SOPS could not verify secrets/secrets.yaml with /var/lib/sops-nix/key.txt."
        error "Refusing to rebuild: user '$auto_username' could be locked out."
        echo "Check the file and host identity against the current recipients; see secrets/README.md."
        exit 1
    fi
fi

pushd "$CONFIG_DIR" >/dev/null

# Keep failure summaries scoped to the current rebuild attempt.
printf 'Rebuild (%s) of %s from %s at %s\n' "$action" "$HOSTNAME" "$CONFIG_DIR" "$(date '+%Y-%m-%d %H:%M:%S')" > "$LOG_FILE"

# Only NixOS uses /etc/nixos, and only the canonical checkout owns it
# (optional override: set SKIP_ETC_NIXOS_LINK=1).
if [[ "$action" == switch && "$PLATFORM" == "nixos" && "$CONFIG_DIR" == "$CANONICAL_CONFIG_DIR" && "${SKIP_ETC_NIXOS_LINK:-0}" != "1" ]]; then
    TARGET_REAL=$(readlink -f /etc/nixos 2>/dev/null || echo "")
    if [[ -L /etc/nixos && "$TARGET_REAL" != "$CONFIG_DIR" ]]; then
        warn "/etc/nixos symlink points elsewhere ($TARGET_REAL). Updating to $CONFIG_DIR" && sudo ln -sfn "$CONFIG_DIR" /etc/nixos || warn "Failed to update symlink"
    elif [[ ! -e /etc/nixos ]]; then
        info "Creating /etc/nixos -> $CONFIG_DIR symlink" && sudo ln -sfn "$CONFIG_DIR" /etc/nixos || warn "Failed to create symlink"
    elif [[ -d /etc/nixos && ! -L /etc/nixos && "$TARGET_REAL" != "$CONFIG_DIR" ]]; then
        warn "/etc/nixos is a real directory (not symlink); leaving it untouched. Set SKIP_ETC_NIXOS_LINK=1 to silence."
    fi
fi

# Report formatting drift without rewriting the checkout mid-rebuild; the
# pre-commit check (make lint) is what enforces it.
if command -v alejandra >/dev/null 2>&1; then
    if ! alejandra --check --quiet . >/dev/null 2>&1; then
        warn "Some Nix files are not formatted; run 'alejandra .' before committing"
    fi
else
    warn "alejandra not found, skipping format check"
fi

# Summarize everything the snapshot deploys beyond HEAD: staged and unstaged
# edits, plus untracked files that are not ignored.
if [[ -n "$CONFIG_SNAPSHOT_DIR" ]]; then
    untracked=$(git ls-files --others --exclude-standard)
    if git diff --quiet HEAD && [[ -z "$untracked" ]]; then
        info "Deploying HEAD ($(git rev-parse --short HEAD)) with no local changes"
    else
        info "Deploying HEAD ($(git rev-parse --short HEAD)) plus local changes:"
        git --no-pager diff --color=always --stat HEAD || true
        if [[ -n "$untracked" ]]; then
            echo "Untracked files included:"
            sed 's/^/  + /' <<< "$untracked"
        fi
    fi
fi

# Fail before nh stops any units if the candidate configuration would make
# Nextcloud load the same app from both its immutable and writable app paths.
if [[ "$PLATFORM" == "nixos" && "$HOSTNAME" == "kim" ]]; then
    info "Checking Nextcloud app ownership..."
    declarative_apps=$(nix eval --raw \
        "$FLAKE_REF#nixosConfigurations.${HOSTNAME}.config.services.nextcloud.extraApps" \
        --apply 'apps: builtins.concatStringsSep "\n" (builtins.attrNames apps)')
    declarative_app_ids=()
    while IFS= read -r app_id; do
        [[ -n "$app_id" ]] && declarative_app_ids+=("$app_id")
    done <<< "$declarative_apps"

    if ! NEXTCLOUD_USE_SUDO=1 "$SCRIPT_DIR/../../homelab/nextcloud/check-nextcloud-app-ownership.sh" "${declarative_app_ids[@]}"; then
        error "Refusing to activate conflicting Nextcloud app ownership"
        exit 1
    fi
    success "Nextcloud app ownership is unambiguous"
fi

# nh handles privilege elevation and prints the generation diff.
# Output is teed to the log; nh degrades to sequential lines when piped.
previous_system_generation=$(readlink -f /run/current-system 2>/dev/null || printf unknown)
info "Rebuilding via nh ($action): $HOSTNAME ($PLATFORM)"
if ! "${NH_REBUILD[@]}" -H "$HOSTNAME" "$FLAKE_REF" 2>&1 | tee -a "$LOG_FILE"; then
    echo ""
    error "Rebuild failed:"
    clean_rebuild_log < "$LOG_FILE" | summarize_rebuild_failure
    error "Full log: $LOG_FILE"
    exit 1
fi

if [[ "$action" == boot ]]; then
    success "Next boot default set for $HOSTNAME. The running configuration has not changed."
    exit 0
fi

success "Rebuild completed successfully!"

if [[ "$PLATFORM" == "nixos" && "$HOSTNAME" == "kim" ]]; then
    info "Running post-switch homelab verification..."
    live_status=0
    [[ ! -t 1 ]] || live_status=1
    if ! HOMELAB_CHECK_BIN=/run/current-system/sw/bin/homelab-check HOMELAB_CHECK_LIVE=$live_status \
        "$SCRIPT_DIR/post-switch-homelab-check.sh" "$previous_system_generation" 2>&1 |
        tee -a "$LOG_FILE"; then
        error "The new generation switched, but Kim did not pass its runtime checks."
        error "Automatic rollback is disabled because application migrations may have run."
        exit 1
    fi
fi

# NixOS hosts clean on a timer (programs.nh.clean in
# modules/nixos/nix-settings.nix). Joyce's Determinate-owned daemon has no
# scheduled cleanup, so keep the same rollback floor after each switch there.
if [[ "$PLATFORM" == "darwin" ]]; then
    info "Cleaning up old generations (keep 5, keep 30d)..."
    if ! "${NH[@]}" clean all --keep 5 --keep-since 30d 2>&1 | tee -a "$LOG_FILE"; then
        warn "Generation cleanup failed"
    fi
fi

success "All done! System is ready."
