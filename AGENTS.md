# Nix configuration guidance

## Purpose and ownership

This flake defines NixOS hosts `kim`, `harry` and `cuno`, nix-darwin host `joyce`, their
Home Manager configuration, and Kim's homelab services.

- `lib/hosts.nix` is the host/fleet inventory. `lib/inventory.nix` validates and
  normalizes it; `flake.nix` and `lib/mksystem.nix` build system outputs from it.
- A script lives beside the Nix file that uses it, with its test beside it as
  `<name>-test.sh` (`make check-scripts` finds every tracked one). A module
  that owns scripts is a directory; `scripts/` holds only repository tooling.
- `machines/<host>.nix` holds host facts. `profiles/<role>.nix` (one per
  inventory role, plus `linux-desktop.nix`) lists the modules a role gets and
  sets their `custom.*` options; modules never branch on a role or host name.
- `modules/` is grouped by purpose: `agents/` (harnesses, their proxy, servers
  and skills), `desktop/`, `security/` (keys, secrets, accounts, boot trust) and
  `terminal/` (shells, editor, version control, CLI tools). `fleet/` and `hjem/`
  stand alone.
- Follow what a host is for, not its OS. `modules/desktop/` serves the
  workstations harry and joyce: what both use sits at its top, the rest in
  `linux/` or `macos/`. `modules/nixos/` is only for settings NixOS hosts share,
  and anything only Kim runs belongs in `homelab/`.
- In a purpose group, a single-file concern is `<name>.nix`, a Home Manager
  module. One that spans systems or owns scripts or data is `<name>/` with
  `home.nix`, `nixos.nix`, `darwin.nix` or `system.nix` (valid on both NixOS and
  nix-darwin).
  `users/maxpw/home.nix` is the Home Manager base every host imports.
- Modules receive `homelab`, `template`, `hostRecord` and (Home Manager)
  `homeFiles` as arguments; do not `import` those helpers by relative path.
- `homelab/inventory/services.nix` owns service metadata and recovery contracts;
  application options and implementation stay in their owning `homelab/`
  module.
- Nix/Home Manager owns systems, packages, shells, and executables; Nixvim
  (`users/maxpw/neovim/`) owns Neovim; Hjem links `users/maxpw/files/managed/`,
  and `managed-darwin/` or `managed-linux-desktop/` on those hosts, from the
  store (rebuild to apply); Home Manager links
  `users/maxpw/files/editable/` into the checkout (edits apply live);
  `pi-config` owns Pi resources (linked from `~/pi-config`, or from its pinned
  input with Nix-built dependencies where that checkout is missing).
  Do not give two systems the same destination.
- Documentation is deliberately small: `README.md`, `BOOTSTRAP.md`,
  `secrets/README.md` and `docs/homelab-recovery.md`. Do not add docs, status
  logs, or backlogs; put a non-obvious reason in a comment in the owning file
  and recovery steps in the recovery runbook.

## Local workflow and checks

Local edits, formatting, evaluation, builds, and tests are safe without asking.
Use `nix develop` when the required repository tools are not already available.
For public third-party MCP servers, discover and call their tools through Executor
rather than connecting to the servers directly. Locally configured, host-specific
MCP tools are unaffected.
Choose checks for the affected behavior; these are not a checklist for every edit:

- Documentation or guidance only: `git diff --check`.
- Changed Nix files: `alejandra --check <files>` and `make lint`.
- Module, inventory, or flake behavior: `nix flake check --no-build`. On
  Darwin this skips `x86_64-linux`, so also run `make check-linux` for homelab,
  Fleet, or regression-test changes.
- Shell scripts: `make check-scripts`. A binary or value the Nix wrapper
  injects uses `: "${NAME:?NAME must be set}"` and tests set it; reserve
  `:=` for real operator-tunable defaults.
- One regression: discover its check in `flake.nix`, then run
  `nix build .#checks.x86_64-linux.<name> --no-link`.
- Broad or release-level work: `nix flake check` (full build checks).

`make build` builds the detected host without switching it. Do not use the full
suite for a documentation edit. Fix failures caused by the change and rerun the
affected checks without asking; report checks that could not run.

Commit small, self-contained changes locally without asking once the relevant
checks pass. Include only your changes for the task. Push only with explicit
permission.

## Safety boundaries and traps

- Never run rebuild, bootstrap, rollback, WSL-image, restore, migration, cleanup,
  or deployment commands against a real host or data unless explicitly requested.
  This does not prohibit regression tests using disposable fixtures or removing
  task-created scratch files. Building/evaluating is not permission to activate
  a configuration or operate a live service.
- Keep secrets encrypted with sops. Never print decrypted values or place keys,
  credentials, mutable service data, or restore artifacts in Git/Nix store.
- Do not edit generated `.pre-commit-config.yaml` or generated hardware config.
- Never change `system.stateVersion` or `home.stateVersion` as a package upgrade.
- Joyce's Nix daemon is owned by Determinate: keep `nix.enable = false`; daemon
  settings live in `/etc/nix/nix.custom.conf` via `machines/joyce.nix`.
- macOS GUI apps belong in Homebrew declarations; activation cleanup is `zap`.
  Self-contained notarized apps may move to
  `modules/desktop/macos/darwin-apps.nix`; follow its non-zapping handover.
- Hyprland comes from the flake input, not nixpkgs.
- For storage/recovery work, use `docs/homelab-recovery.md`. Never point
  restore or provisioning tools at live paths or unconfirmed disks.
