# Secrets Management with sops-nix

This directory contains encrypted secrets managed by [sops-nix](https://github.com/Mic92/sops-nix).

The age private key for decrypting secrets is stored in **1Password** for secure backup and easy access across machines.

## Initial Setup

### Setting up a New NixOS Machine

Harry and Kim read system secrets from the root-owned file
`/var/lib/sops-nix/key.txt`. On a fresh installation, boot into the
installed system and sign in to 1Password. Run this in Bash to validate
the identity before installing it. The final link fails if a key already
exists. Keep the previous key available during any later rotation.

```bash
nix-shell -p _1password-cli age
set -eo pipefail
eval "$(op signin)"
sudo -v
sudo install -d -m 0700 /var/lib/sops-nix
op item get "sops nixos pq" --vault Personal --fields password --reveal |
  sudo sh -ec '
    cd /var/lib/sops-nix
    tmp=$(mktemp .key.XXXXXXXX)
    trap "rm -f -- $tmp" EXIT
    cat > "$tmp"
    "$1" -y "$tmp"
    ln -T "$tmp" key.txt
  ' sh "$(command -v age-keygen)"
```

Check the public recipient against `admin_max` before running `make rebuild`.
Harry has no Home Manager secrets. Keep its user account free of admin
identity copies.

### Darwin and WSL

These hosts use the user identity for the CLIProxyAPI client token and
Home Manager secrets. On a fresh account, run the following in Bash.

```bash
nix-shell -p _1password-cli age
set -eo pipefail
eval "$(op signin)"
umask 077
mkdir -p ~/.config/sops/age
(
  cd ~/.config/sops/age
  tmp=$(mktemp .key.XXXXXXXX)
  trap 'rm -f -- "$tmp"' EXIT
  op item get "sops nixos pq" --vault Personal --fields password --reveal > "$tmp"
  age-keygen -y "$tmp"
  ln "$tmp" keys.txt
)
```

### Verify your public key in .sops.yaml

Confirm the public key printed above matches the `admin_max` recipient in
`../.sops.yaml`. If intentionally rotating it, update the public recipient and
run `sops updatekeys -y` then `sops rotate -i` on every `secrets/*.yaml` while
the old key is still available.

## Usage

NixOS secrets are decrypted by system sops-nix under `/run/secrets`. Darwin
and WSL use the user age identity for the CLIProxyAPI client token and Home
Manager user secrets. Headless NixOS uses `github-ssh-private-key` from `secrets.yaml` and
`tangled-ssh-private-key` from `tangled-ssh.yaml`. Desktop hosts use the
1Password SSH agent instead.

### Adding or rotating a single value

Write one value without opening an editor or echoing it:

```bash
nix-shell -p sops --run 'sops set --value-stdin secrets/secrets.yaml "[\"linear-api-key\"]"'
```

Paste the value as JSON (a quoted string), then commit `secrets/secrets.yaml`
before rebuilding another machine.

## Important Security Notes

- **NEVER** commit `~/.config/sops/age/keys.txt` (your private key) to git
- Only commit encrypted `.yaml` files, never plaintext secrets
- The `.sops.yaml` file contains public keys only - safe to commit
- The age private key is backed up in **1Password** (vault: Personal, item: "sops nixos pq")
- Keep the 1Password account secure with a strong master password and 2FA

## Recipient and disaster-recovery status

Every file has two hybrid post-quantum recipients (`age1pq1…`, ML-KEM-768 +
X25519, age 1.3; generated with `age-keygen -pq`):

- `admin_max`, whose private age key is stored in 1Password and is used for
  editing and bootstrapping machines.
- `kim`, Kim's own identity in `/var/lib/sops-nix/key.txt` beside the copied
  admin key, so the server can keep decrypting secrets if the copied admin key
  is unavailable. It never leaves Kim. SSH host keys cannot be post-quantum
  recipients, so it is no longer derived from one.

Until 2026-12 the files were encrypted only to X25519 recipients, and those
ciphertexts remain in the public Git history. The old identity (1Password item
"sops nixos") still opens them, and a future quantum attacker could too: a value
that was committed before the migration is exposed until it is rotated. When
replacing a recipient, run `sops updatekeys` **and** `sops rotate -i` so the
data key itself changes; `updatekeys` alone rewraps the old data key.

The host recipient is an operational fallback, not independent disaster
recovery: the host key is on the same root disk as the system. Loss of both the
machine and 1Password would still make the secrets, including the Borg
passphrase, unrecoverable.

An offline recovery identity is still missing. Once its public recipient is in
`.sops.yaml`, generate it with `age-keygen -pq` and rewrap the data key with
`nix-shell -p sops --run 'sops updatekeys secrets/secrets.yaml'`.

## Rotating Secrets

To change the password:

```bash
nix-shell -p sops --run "sops secrets/secrets.yaml"
# Edit the password, save and exit
# Rebuild your system
```

## Troubleshooting

If decryption fails, check the identity for the affected host.

- On Harry and Kim, check that `/var/lib/sops-nix/key.txt` is a regular
  file owned by root with mode `0600`. Run `make rebuild` only when ready
  to activate. Its preflight checks that the key decrypts `secrets.yaml`.
- On Darwin and WSL, check `~/.config/sops/age/keys.txt` and compare
  the output of `age-keygen -y ~/.config/sops/age/keys.txt` with the
  recipient in `.sops.yaml`.

Confirm that the encrypted file includes the intended recipient. For a
missing identity, follow [Initial Setup](#initial-setup).
