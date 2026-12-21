# Nix configuration

This flake manages four hosts:

- `kim`, an x86_64 NixOS homelab;
- `harry`, a Framework Laptop 13 Pro running NixOS and Hyprland;
- `cuno`, an x86_64 NixOS-WSL environment;
- `joyce`, an Apple Silicon nix-darwin workstation.

## Layout

- `lib/`: host inventory (`hosts.nix`) and the plumbing that builds hosts from it.
- `overlays.nix`: package overlays (agent CLIs, unstable picks, pins, `packages/`).
- `machines/`: per-host facts. `profiles/`: one file per host role, listing its
  modules and setting their options.
- `modules/`: every module, with the module system in the path: `home/`,
  `nixos/`, `darwin/` for single files, `<concern>/{home,nixos,darwin,system}.nix`
  for concerns that span systems or own scripts.
- `homelab/`: Kim's services; `homelab/inventory/services.nix` holds their
  exposure, state, backup, monitoring and recovery metadata.
- `users/maxpw/`: the Home Manager base (`home.nix`), Nixvim (`neovim/`) and
  dotfiles. Dotfiles live in `files/managed/` (Hjem store links, rebuild to apply) or
  `files/editable/` (links into this checkout, edits apply live).
- `packages/`: repository-built packages and their updaters.
- `scripts/`: repository tooling (`rebuild/`, `ci/`, `dev/`).
- `tests/`: flake checks (`tests/default.nix` registers them).

A script lives beside the Nix file that uses it, and its test beside it as
`<name>-test.sh`; a module that owns scripts is a directory.

## Workflow

- New machine: [BOOTSTRAP.md](BOOTSTRAP.md). Secrets: [secrets/README.md](secrets/README.md).
- Homelab restore: [docs/homelab-recovery.md](docs/homelab-recovery.md).
- `make help` lists targets. `make update-all` refreshes every pin without
  deploying; review the diff and build before `make rebuild`.
- Which checks to run for a change: [AGENTS.md](AGENTS.md#local-workflow-and-checks).

## Tailscale control plane

Run these commands from the repository root. OpenTofu runs separately from
NixOS activation. Use one operator machine and one checkout for changes.
State and backups under `$XDG_STATE_HOME/nix-config/tailscale` contain the
full policy. The default root is `~/.local/state`.

`nix run .#tailnet -- validate` caches the locked provider and checks the
configuration. Then `nix run .#tailnet -- test` exercises import, drift
detection and both Roam changes against a local API fixture with temporary
SOPS credentials.

1. Set `TAILSCALE_OAUTH_CLIENT_ID` and `TAILSCALE_OAUTH_CLIENT_SECRET` with
   `sops secrets/tailscale.yaml`. This credential file stays on the operator
   machine and Git ignores it. Import needs `policy_file:read` and
   `services:read`. For deployment use `policy_file` and `services`.
2. Edit the tracked configuration with `sops secrets/tailscale-config.yaml`.
   Keep `policy` and `services` as multiline strings so SOPS encrypts comments
   and service names too. The Nix inventory still lists the service names.
   To bootstrap a new configuration, start with only the stable tailnet ID
   in `tailnet` and the Roam login in `roamUser`.
3. Run `nix run .#tailnet -- import` to adopt existing services and policy.
   Missing services and unexpected ports stop adoption. The first import
   saves the encrypted documents after a clean plan. Reruns keep local edits.
4. Review the action summary with `nix run .#tailnet -- plan`. Run
   `nix run .#tailnet -- apply` in a private terminal to review the full diff
   before confirming. Avoid concurrent admin edits. The provider writes the
   whole policy. Keep state, plans and terminal logs out of Git.

For Roam, first confirm `svc:roam` is unused. The service API can overwrite a
name that already exists. Run `nix run .#tailnet -- stage-roam`, review and
apply the service, then run `nix run .#tailnet -- grant-roam` and review and
apply the policy. Each staging command requires a clean starting plan.

Add `roam.liger-shilling.ts.net` in Roam's Public address settings. Remove
`provisionOnly` from the Roam inventory entry when the service is ready for
Kim to advertise. After the next authorized activation, verify sign-in at
`https://roam.liger-shilling.ts.net/` from another device before retiring
the Fleet forward and the temporary node HTTPS route.
