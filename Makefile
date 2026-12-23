.PHONY: help bootstrap rebuild boot rebuild-processes cleanup-rebuild check-scripts check-linux lint update update-all build plsfix generations rollback gc wsl info

# Default target
.DEFAULT_GOAL := help

# Configuration
SCRIPT_DIR := scripts
CONFIG_DIR := $(shell pwd)
# Only update commands inherit temporary GitHub credentials.
UPDATE_AUTH := $(SCRIPT_DIR)/dev/with-github-auth.sh
# Every script's test sits beside it as <name>-test.sh.
SHELL_SCRIPTS = $(shell git ls-files '*.sh')
SCRIPT_TESTS = $(shell git ls-files '*-test.sh')

help: ## Show this help message
	@echo "Nix-Config Management Commands"
	@echo ""
	@echo "Usage: make [target]"
	@echo ""
	@echo "Available targets:"
	@awk 'BEGIN {FS = ":.*##"; printf ""} /^[a-zA-Z_-]+:.*?##/ { printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

bootstrap: ## Bootstrap a new system (initial setup)
	@echo "Starting bootstrap process..."
	@$(SCRIPT_DIR)/rebuild/bootstrap.sh

rebuild: ## Build and switch this checkout's configuration (NixOS/Darwin)
	@$(SCRIPT_DIR)/rebuild/nixos-rebuild.sh "$(CONFIG_DIR)"

boot: ## Build and set the next boot default without switching now (native NixOS)
	@$(SCRIPT_DIR)/rebuild/nixos-rebuild.sh "$(CONFIG_DIR)" boot

rebuild-processes: ## Show the identity-checked active rebuild process tree
	@$(SCRIPT_DIR)/rebuild/lib/rebuild-state.sh list

cleanup-rebuild: ## Stop only the tracked active rebuild process tree
	@$(SCRIPT_DIR)/rebuild/lib/rebuild-state.sh cleanup

update: ## Refresh pins except homelab inputs, container images, and custom packages (no deployment)
	@$(UPDATE_AUTH) $(SCRIPT_DIR)/dev/update.sh

update-all: ## Refresh every repo-managed pin, homelab and packages included (no deployment)
	@$(UPDATE_AUTH) $(SCRIPT_DIR)/dev/update.sh --all

check-scripts: ## Run shell syntax, ShellCheck, and safety regression tests
	@command -v shellcheck >/dev/null || { echo "shellcheck not on PATH; run inside 'nix develop'" >&2; exit 1; }
	@set -e; for script in $(SHELL_SCRIPTS); do bash -n "$$script"; done
	@shellcheck --severity=warning $(SHELL_SCRIPTS)
	@printf '%s\n' $(SCRIPT_TESTS) | xargs -P 8 -n 1 sh -c 'out=$$(bash "$$0" 2>&1) && echo "ok: $$0" || { printf "%s\nFAILED: %s\n" "$$out" "$$0" >&2; exit 1; }'

check-linux: ## Evaluate every x86_64-linux check (forces regression assertions on any host)
	@$(SCRIPT_DIR)/dev/check-linux-eval.sh

lint: ## Run Nix linters (statix, deadnix) and format check
	nix build .#checks.$$(nix eval --impure --raw --expr builtins.currentSystem).pre-commit-check --no-link

build: ## Build system configuration without switching
	@echo "Building system configuration..."
	@$(SCRIPT_DIR)/rebuild/nixos-build.sh "$(CONFIG_DIR)"
	@echo "Build complete!"

plsfix: ## Ask Pi to fix the last logged Nix rebuild error
	@$(SCRIPT_DIR)/bin/plsfix

generations: ## List system generations
	@echo "System generations:"
	@sudo nix-env --list-generations --profile /nix/var/nix/profiles/system

rollback: ## Rollback to previous generation (Kim re-runs its homelab checks)
	@$(SCRIPT_DIR)/rebuild/nixos-rollback.sh

gc: ## Delete old generations now (keeps the last 5 and anything from 30 days)
	@nh clean all --keep 5 --keep-since 30d

wsl: ## Build the WSL import image
	@echo "Building WSL import image..."
	@mkdir -p .artifacts
	@nix build ".#nixosConfigurations.cuno.config.system.build.tarballBuilder" --out-link .artifacts/wsl-builder
	@sudo rm -f .artifacts/nixos.wsl
	@sudo .artifacts/wsl-builder/bin/nixos-wsl-tarball-builder "$(CONFIG_DIR)/.artifacts/nixos.wsl"
	@test -s .artifacts/nixos.wsl
	@echo "WSL image: $(CONFIG_DIR)/.artifacts/nixos.wsl"

info: ## Show system information
	@echo "System Information:"
	@echo "  Platform:    $$(uname -s)"
	@echo "  Hostname:    $$(hostname)"
	@echo "  User:        $$(whoami)"
	@echo "  Config dir:  $(CONFIG_DIR)"
	@echo "  Nix version: $$(nix --version)"
	@if [ -f "flake.lock" ]; then \
		echo "  Last update: $$(stat -c %y flake.lock 2>/dev/null || stat -f '%Sm' flake.lock)"; \
	fi
