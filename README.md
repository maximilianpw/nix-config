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
- `modules/`: shared modules by purpose: `agents/`, `desktop/` (harry and joyce,
  with `linux/` and `macos/` for what differs), `security/`, `terminal/`,
  `fleet/`, `hjem/`, and `nixos/` for settings every NixOS host can share. A
  concern that spans systems or owns scripts is `<concern>/{home,nixos,darwin,system}.nix`.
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
full policy. The default root is `~/.local/state`. Kim's encrypted Borg backup
includes them.

`nix run .#tailnet -- validate` caches the locked provider and checks the
configuration. Then `nix run .#tailnet -- test` exercises import, drift
detection, servers, auth keys and both Roam changes against a local API
fixture with temporary SOPS credentials.

1. Set `TAILSCALE_OAUTH_CLIENT_ID` and `TAILSCALE_OAUTH_CLIENT_SECRET` with
   `sops secrets/tailscale.yaml`. This credential file stays on the operator
   machine and Git ignores it. Import needs the `:read` form of `policy_file`,
   `services`, `dns`, `feature_settings`, `networking_settings`, `devices:core`
   and `devices:posture_attributes`. For deployment grant write access to all
   of them, plus `auth_keys`, and select `tag:homelab`.
2. Edit the tracked configuration with `sops secrets/tailscale-config.yaml`.
   Keep `policy`, `services`, `settings`, `dns` and `servers` as multiline
   strings so SOPS encrypts comments and names too. The Nix inventory still
   lists the service names.
   To bootstrap a new configuration, start with only the stable tailnet ID
   in `tailnet` and the Roam login in `roamUser`.
3. Run `nix run .#tailnet -- import` to adopt existing services, policy,
   tailnet settings and DNS. Settings the credential cannot read stay
   unmanaged. Missing services and unexpected ports stop adoption. The first
   import saves the encrypted documents after a clean plan. Reruns keep local
   edits.
4. Review the action summary with `nix run .#tailnet -- plan`. Run
   `nix run .#tailnet -- apply` in a private terminal to review the full diff
   before confirming. Avoid concurrent admin edits. The provider writes the
   whole policy and DNS configuration. Keep state, plans and terminal logs
   out of Git.

To add a server, run `nix run .#tailnet -- auth-key` and use the key with
`tailscale up --auth-key`. The key works once and never enters the state. Then
adopt its tags and key expiry with `nix run .#tailnet -- add-server NAME NODE_ID`,
where the ID is `tailscale status --json | jq -r .Self.ID` on that server. Run
it again after a rebuild gives the server a new ID. Personal devices stay
unmanaged so their keys keep expiring. Logins, users and device removal remain
in the admin console.

Kim advertises `svc:roam` over HTTPS to the tailnet. Roam must list
`roam.liger-shilling.ts.net` under Settings → Public address. The desktop
launchers open the HTTPS address from the homelab inventory directly.
A NixOS rebuild configures Serve. It does not apply OpenTofu changes.
The service API can overwrite a name, so verify that new names are unused
before provisioning them.
