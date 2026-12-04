# Bootstrap Guide

How to get this config running on a machine, from "blank hardware" to "daily
driver". There are three scenarios, from most to least work:

1. [Brand-new NixOS machine from an ISO](#scenario-1-new-nixos-machine-from-an-iso)
   (harry, whose config already exists: [Installing harry](#installing-harry-framework-laptop-13-pro))
2. [New (or wiped) Mac](#scenario-2-new-or-wiped-mac)
3. [Reinstalling an existing host / repo already cloned](#scenario-3-existing-host)

In all cases the finishing move is the same: run `./scripts/rebuild/bootstrap.sh`
from the clone. It checks prerequisites, enables flakes, verifies the host is in
the inventory, checks the Darwin user age key, and offers the first rebuild,
which then maintains `/etc/nixos` and guards the NixOS age key. Run
`./scripts/rebuild/bootstrap.sh --dry-run` to see what it would do.

> **The one dangerous gap to know about (NixOS):** the user password is a
> sops secret. If the age key is not at `/var/lib/sops-nix/key.txt` before
> the first rebuild, the user is created with **no password** — you're locked
> out. `nixos-rebuild.sh` checks for this and refuses to switch, but do the
> key step early and deliberately.

## Scenario 1: New NixOS machine from an ISO

The bootstrap script does **not** install NixOS — these first steps are
manual, from the installer ISO.

### 1. Install NixOS

Boot the ISO, then partition and install. Two options:

- **Manual/graphical install**: use the installer as usual. Keep the
  generated `hardware-configuration.nix` — you'll need it in step 3.
- **Disko**: see "Storage identities" in
  [docs/homelab-recovery.md](docs/homelab-recovery.md). From a reviewed checkout,
  set the machine's stable disk by-id in `machines/hardware/<host>-disko.nix`
  (adapt `kim-disko.nix` for a new host). Evaluate the locked app first; run
  destructive mode only after checking the plan and `lsblk` on that exact
  machine:

  ```bash
  layout=./machines/hardware/<host>-disko.nix
  target=$(nix --experimental-features "nix-command flakes" eval \
    --impure --raw --expr \
    "(import (builtins.toPath \"$PWD/$layout\")).disko.devices.disk.main.device")
  [[ -b $target ]] || { echo "declared target is not a block device" >&2; exit 1; }
  sudo nix --experimental-features "nix-command flakes" run .#disko -- \
    --dry-run "$layout"
  read -r -p "Type the exact target to erase ($target): " confirmation
  [[ $confirmation == "$target" ]] || { echo "aborted" >&2; exit 1; }
  # DESTRUCTIVE: erases only the target declared in the reviewed layout above
  sudo nix --experimental-features "nix-command flakes" run .#disko -- \
    --mode disko "$layout"
  sudo nixos-install
  ```

Create your user during install (or in the minimal config) so you can log in.

harry is installed from the flake instead; see
[Installing harry](#installing-harry-framework-laptop-13-pro).

### 2. First boot: clone the repo

Clone over **HTTPS** — the machine has no GitHub SSH key yet:

```bash
nix-shell -p git
git clone https://github.com/maximilianpw/nix-config.git ~/nix-config
cd ~/nix-config
```

### 3. Add the new host to the flake (skip if reinstalling a known host)

The flake only knows `kim`, `harry`, `cuno`, and `joyce`. A new machine
needs (see [Adding a new host](#adding-a-new-host)):

1. `machines/<hostname>.nix` + hardware config under `machines/hardware/`
2. A typed entry in `lib/hosts.nix`
3. A Darwin login mapping in `scripts/rebuild/lib/host-detect.sh` (Linux uses its
   actual hostname; WSL is detected explicitly)

Commit and push these from an existing machine if possible, so the new
machine can just pull a working config.

### 4. Place the sops age key (prevents lockout)

The key lives in 1Password (vault: Personal, item: "sops nixos pq"). Full
details in `secrets/README.md`; the short version:

```bash
mkdir -p ~/.config/sops/age
nix-shell -p _1password-cli --run \
  'eval $(op signin); op item get "sops nixos pq" --fields password --reveal' \
  >> ~/.config/sops/age/keys.txt
chmod 600 ~/.config/sops/age/keys.txt

sudo mkdir -p /var/lib/sops-nix
sudo cp ~/.config/sops/age/keys.txt /var/lib/sops-nix/key.txt
sudo chmod 600 /var/lib/sops-nix/key.txt
sudo chown root:root /var/lib/sops-nix/key.txt
```

### 5. Bootstrap and rebuild

```bash
cd ~/nix-config
./scripts/rebuild/bootstrap.sh
```

Say yes to the initial rebuild at the end (or run `make rebuild` later).
The first build is large; it uses the committed, CI-tested `flake.lock`
(pass `--update` only if you deliberately want fresh inputs).

### 6. Post-install checklist

Config is now reproduced; **data and credentials are not**. After the first
successful rebuild:

- [ ] Sign in to the 1Password app and enable the SSH agent (unlocks git
      pushes and `fleet` SSH)
- [ ] Switch the repo remote to SSH:
      `git remote set-url origin git@github.com:maximilianpw/nix-config.git`
- [ ] `sudo tailscale up` — join the tailnet (fleet/remote-dev relies on it)
- [ ] Restore homelab data in the safe, version-matched order from
      [docs/homelab-recovery.md](docs/homelab-recovery.md); never extract over
      live service paths
- [ ] Verify secrets decrypted: `ls -la /run/secrets/`

## Installing harry (Framework Laptop 13 Pro)

harry's config already exists, so the stock installer partitions the disk
with Disko and `nixos-install --flake .#harry` installs the final system,
Hyprland included. There is no custom image and no rebuild afterwards. Only
the drive serial and the generated hardware file are filled in on the laptop.
The disk is a Samsung 990 EVO Plus 2 TB, encrypted with LUKS (layout in
`machines/hardware/harry-disko.nix`).

### On the Mac

1. Push the current config; the laptop clones it over HTTPS.
2. Download the **Minimal ISO, 64-bit Intel/AMD** from
   <https://nixos.org/download/> and write it to a USB stick (8 GB+). With
   `dd`, check the disk number twice, since it overwrites the whole device:

   ```bash
   diskutil list                    # find the stick, e.g. /dev/disk4
   diskutil unmountDisk /dev/diskN
   sudo dd if=nixos-minimal-*.iso of=/dev/rdiskN bs=4m status=progress
   ```

3. Have 1Password at hand: the installer needs the account's email, Secret
   Key and password to fetch the age key, plus the Rex package token.

### In the installer

1. Power on tapping **F2**, set *Administer Secure Boot → Enforce Secure
   Boot* to **Disabled**, save with F10. Then power on tapping **F12** and
   pick the USB stick.
2. In the boot menu choose the entry that is **not** marked LTS: Panther
   Lake Wi-Fi and graphics need the newest kernel. You are logged in as
   `nixos` with passwordless sudo.
3. Join Wi-Fi with `nmtui`.
4. Switch the console to Colemak-DH. The LUKS passphrase is typed with the
   layout active here, and the boot prompt uses Colemak-DH. Type this line
   on the default QWERTY layout:

   ```bash
   nix-shell -p ckbcomp --run 'ckbcomp -layout us -variant colemak_dh' | sudo loadkeys
   ```

5. Clone the repository and stay in the `git` shell for the remaining steps:

   ```bash
   nix-shell -p git
   git clone https://github.com/maximilianpw/nix-config.git ~/nix-config
   cd ~/nix-config
   ```

6. Place the Rex token in `/etc/nix/netrc` with the NixOS command from
   [Rex package token](#rex-package-token); without it the flake fails to
   evaluate with HTTP 401.
7. Fill in the drive serial. Use the `nvme-Samsung_SSD_990_EVO_Plus_2TB_…`
   entry without `_1` or `-part`:

   ```bash
   ls -l /dev/disk/by-id/nvme-Samsung*
   sed -i 's/REPLACE-WITH-SERIAL/<serial>/' machines/hardware/harry-disko.nix
   ```

8. Partition, encrypt and mount: run the Disko block from
   [Scenario 1, step 1](#1-install-nixos) with
   `layout=./machines/hardware/harry-disko.nix`, **without** its final
   `sudo nixos-install`. It erases the drive, asks twice for the new LUKS
   passphrase, and mounts everything under `/mnt`.
9. Replace the placeholder hardware file. Filesystems come from Disko, so
   they are left out:

   ```bash
   sudo nixos-generate-config --no-filesystems --root /mnt \
     --show-hardware-config > machines/hardware/harry.nix
   ```

10. Fetch the age key (1Password offers to add the account on first
    sign-in) and place it before installing. Without it the user is created
    with no password:

    ```bash
    NIXPKGS_ALLOW_UNFREE=1 nix-shell -p _1password-cli --run \
      'eval $(op signin); op item get "sops nixos pq" --fields password --reveal' \
      > /tmp/key.txt
    sudo install -d -m 0700 /mnt/var/lib/sops-nix
    sudo install -m 0600 -o root -g root /tmp/key.txt /mnt/var/lib/sops-nix/key.txt
    ```

11. Install. Most of the system comes from the binary caches:

    ```bash
    sudo nixos-install --flake .#harry --no-root-passwd
    ```

12. Carry the edited checkout, the Rex token and the user age key into the
    new system, then reboot:

    ```bash
    sudo cp -a ~/nix-config /mnt/home/maxpw/nix-config
    sudo install -D -m 0600 /tmp/key.txt /mnt/home/maxpw/.config/sops/age/keys.txt
    sudo install -m 0640 -o root -g wheel /etc/nix/netrc /mnt/etc/nix/netrc
    sudo nixos-enter --root /mnt -c \
      'chown -R maxpw:users /home/maxpw/nix-config /home/maxpw/.config'
    rm /tmp/key.txt
    reboot
    ```

### After the first boot

1. Type the LUKS passphrase, then log in as `maxpw` at tuigreet; Hyprland
   starts.
2. Format and commit the two machine-local edits:

   ```bash
   cd ~/nix-config
   nix fmt machines/hardware/harry.nix
   git add machines/hardware/harry.nix machines/hardware/harry-disko.nix
   git commit -m "feat(harry): record disk serial and generated hardware config"
   ```

3. Run `./scripts/rebuild/bootstrap.sh` once; it links `/etc/nixos` and
   checks the keys.
4. Work through the [post-install checklist](#6-post-install-checklist)
   (1Password SSH agent, SSH remote, push, `sudo tailscale up`).
5. Laptop extras: `fprintd-enroll` for the fingerprint reader, and
   `fwupdmgr refresh && fwupdmgr update` for firmware.
6. Enrol harry in Fleet and, optionally, give it its own sops recipient:
   [Adding a new host](#adding-a-new-host), steps 4 and 5.

## Scenario 2: New (or wiped) Mac

1. **Xcode Command Line Tools** (provides real `git`):

   ```bash
   xcode-select --install
   ```

2. **Determinate Nix installer** (the config assumes it: `nix.enable = false`
   in `machines/joyce.nix`, daemon managed by Determinate):

   ```bash
   curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
   ```

3. **Homebrew** — nix-darwin manages casks/brews but does not install
   Homebrew itself; the first `darwin-rebuild` fails without it:

   ```bash
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   ```

4. **Clone and bootstrap** (HTTPS — no SSH keys yet):

   ```bash
   git clone https://github.com/maximilianpw/nix-config.git ~/nix-config
   cd ~/nix-config
   mkdir -p ~/.config/sops/age
   nix-shell -p _1password-cli --run \
     'eval $(op signin); op item get "sops nixos pq" --fields password --reveal' \
     >> ~/.config/sops/age/keys.txt
   chmod 600 ~/.config/sops/age/keys.txt
   ./scripts/rebuild/bootstrap.sh
   ```

   Note: macOS Nix settings (caches, trusted-users) live in
   `/etc/nix/nix.custom.conf`, managed by the darwin config — not
   `nix.settings`.

5. **Post-install**: create/upload a GitHub SSH key if needed, switch the repo
   remote to SSH, and start Tailscale.

## Scenario 3: Existing host

Repo already cloned (or host already in the flake — e.g. reinstalling
Kim):

```bash
cd ~/nix-config
./scripts/rebuild/bootstrap.sh   # or `make bootstrap`
```

On NixOS, place the system age key first (Scenario 1, step 4 above). On
Darwin, place the user age key first (Scenario 2, step 4 above). The script
checks and will tell you if either key is missing.

## Adding a new host

1. **Machine config**: create `machines/<hostname>.nix` (boot, hardware,
   services). Generate hardware config on the machine with
   `nixos-generate-config --show-hardware-config` and store it under
   `machines/hardware/<hostname>.nix` (see `machines/kim.nix` for how
   Kim imports its hardware files).
2. **Inventory entry** in `lib/hosts.nix` (flake outputs are derived from it):

   ```nix
   <hostname> = {
     system = "x86_64-linux";
     user = "maxpw";
     os = "nixos";
     linuxDesktop = false;
     hardwareModules = [];
     role = "nixos-homelab"; # or nixos-laptop, nixos-wsl, darwin-workstation
     longRunningAgents = false;
     # Replace null after generating the machine-local client key.
     client = null;
   };
   ```

3. **Host detection**: Linux must report the same hostname as the inventory
   key. Only Darwin needs a login mapping in `scripts/rebuild/lib/host-detect.sh`.
4. **Fleet identity**: generate a dedicated client key outside the repository
   (`ssh-keygen -t ed25519 -f ~/.ssh/fleet_ed25519 -C "fleet <hostname>"`),
   add only its public key and stable IPv4/IPv6 Tailscale addresses to the
   host's `client` record in `lib/hosts.nix`, then apply the normalized trust
   set to the peers.
5. **Secrets** (NixOS only): place the admin Age identity from 1Password. To
   give the new machine its own recipient, run `age-keygen -pq` on it, append
   the identity to `/var/lib/sops-nix/key.txt`, add only the printed
   `age1pq1…` recipient to `.sops.yaml`, then run `sops updatekeys -y` on
   every `secrets/*.yaml`.
6. Commit, push, and run the bootstrap on the new machine. Start Tailscale and
   verify the inventory key resolves through MagicDNS before testing Fleet.

For WSL, `make wsl` builds the import image at `.artifacts/nixos.wsl`. On
Windows, in an administrator PowerShell:

```powershell
wsl --install --no-distribution   # reboot if prompted
wsl --import Cuno $env:USERPROFILE\Cuno C:\path\to\nixos.wsl
wsl -d Cuno
```

Then clone the repository inside Cuno, place the sops age key, and run
`sudo nixos-rebuild switch --flake .#cuno`.

### Rex package token

Until Rex's first release, every machine that evaluates this flake needs a
`pkgs.superlogical.com` token in a netrc file kept out of Git, sops and the
store; without it evaluation fails with HTTP 401. CI uses `tests/stubs/rex`.

- NixOS: `/etc/nix/netrc`, `root:wheel`, mode `0640`:

  ```sh
  read -rs token
  printf 'machine pkgs.superlogical.com\nlogin rex\npassword %s\n' "$token" \
    | sudo install -m 0640 -o root -g wheel /dev/stdin /etc/nix/netrc
  unset token
  ```

- Joyce (Determinate): `/etc/determinate/rex.netrc`, mode `0600` root;
  `machines/joyce.nix` lists it under `additionalNetrcSources`.

## Day-to-day commands

Run `make help` for the supported targets. The `nr` shell alias runs `make -C ~/nix-config rebuild`. Rebuild does
**not** auto-commit — commit manually (pre-commit hook lints).

## Troubleshooting

### Flakes not working

Ensure experimental features are enabled:

```bash
nix config show | grep experimental
```

### Locked out after first NixOS rebuild (no password)

The rebuild ran without the sops age key. Boot the previous generation from
the bootloader menu (or use root/installer access), place the key at
`/var/lib/sops-nix/key.txt` (Scenario 1, step 4), and rebuild again.

### /etc/nixos is a directory

Back it up first, then symlink:

```bash
sudo mv /etc/nixos /etc/nixos.backup
sudo ln -sfn ~/nix-config /etc/nixos
```

### Build failures

```bash
# View the last rebuild's output (created on first rebuild)
cat ~/.local/state/nix-config/rebuild.log

# Validate the flake without building
nix flake check --no-build
```

### Secrets not decrypting

See the troubleshooting section in `secrets/README.md` — usually the age key
is missing from `/var/lib/sops-nix/key.txt` or doesn't match `.sops.yaml`.

## Support

- Main [README.md](README.md) for configuration details
- `lib/mksystem.nix` for how hosts are wired
- NixOS manual: https://nixos.org/manual/
- nix-darwin: https://github.com/nix-darwin/nix-darwin
