#!/usr/bin/env bash
# Installs TARGET_HOST from the repository snapshot on the installer ISO
# (modules/installer/nixos.nix). Every step that can fail without touching the
# disk runs before the single typed confirmation that erases it.
#
#   install-<host>              interactive install
#   install-<host> receive-key  SSH entry point: reads the sops admin age key
#                               on stdin and keeps it in RAM at KEY_FILE
set -euo pipefail

: "${TARGET_HOST:?TARGET_HOST must be set}"
: "${TARGET_USER:?TARGET_USER must be set}"
: "${CONFIG_SNAPSHOT:?CONFIG_SNAPSHOT must be set}"
: "${CONFIG_REV:?CONFIG_REV must be set}"
: "${REPO_URL:?REPO_URL must be set}"
: "${KEY_FILE:?KEY_FILE must be set}"
: "${WORK_DIR:?WORK_DIR must be set}"
: "${DISK_BY_ID:?DISK_BY_ID must be set}"
: "${MOUNT_ROOT:?MOUNT_ROOT must be set}"
: "${HOST_KEY_FILE:?HOST_KEY_FILE must be set}"

placeholder=REPLACE-WITH-SERIAL
checkout=$WORK_DIR/nix-config
history=$WORK_DIR/history
layout=$checkout/machines/hardware/$TARGET_HOST-disko.nix

die() {
  printf 'install-%s: %s\n' "$TARGET_HOST" "$*" >&2
  exit 1
}

step() {
  printf '\n==> %s\n' "$*"
}

admin_recipient() {
  sed -n 's/^ *- &admin_max \(age1[0-9a-z]*\)$/\1/p' "$CONFIG_SNAPSHOT/.sops.yaml"
}

receive_key() {
  local expected actual staged
  expected=$(admin_recipient)
  [[ -n $expected ]] || die "no &admin_max recipient in .sops.yaml"
  umask 077
  staged=$(mktemp "$KEY_FILE.XXXXXX")
  # shellcheck disable=SC2064 # expand now: $staged is local
  trap "rm -f '$staged'" EXIT
  cat > "$staged"
  actual=$(age-keygen -y "$staged" 2> /dev/null) || die "stdin is not an age identity"
  [[ $actual == "$expected" ]] || die "this is not the sops admin key named in .sops.yaml"
  mv "$staged" "$KEY_FILE"
  trap - EXIT
  echo "Key received; the laptop continues on its own."
}

ensure_network() {
  until curl --silent --fail --head --max-time 10 https://cache.nixos.org/nix-cache-info > /dev/null; do
    read -r -p "No internet. Press Enter to join Wi-Fi with nmtui (quit it when connected)..."
    nmtui connect || true
  done
}

prepare_checkout() {
  rm -rf "$WORK_DIR"
  mkdir -p "$WORK_DIR"
  cp -R "$CONFIG_SNAPSHOT" "$checkout"
  chmod -R u+w "$checkout"
  # History is attached after the install: root reads this tree through Nix,
  # and a .git owned by another user fails libgit2's ownership check.
  git clone --quiet --no-checkout "$REPO_URL" "$history"
}

# Prints the by-id name of the target drive, recording its serial in the
# layout when the layout still holds the placeholder.
find_disk() {
  local declared name prefix path entry
  local -a found=()
  declared=$(sed -n 's|^ *device = "/dev/disk/by-id/\([^"]*\)";$|\1|p' "$layout")
  [[ $declared =~ ^[^[:space:]]+$ ]] || die "expected exactly one by-id device in $layout"
  name=$declared
  if [[ $name == *"$placeholder" ]]; then
    prefix=${name%"$placeholder"}
    for path in "$DISK_BY_ID/$prefix"*; do
      entry=${path##*/}
      # Namespace (_1) and partition (-partN) links are not the drive.
      [[ ${entry#"$prefix"} =~ ^[A-Za-z0-9]+$ ]] && found+=("$entry")
    done
    ((${#found[@]} == 1)) || die "expected one ${prefix}<serial> drive, found ${#found[@]}: ${found[*]:-none}"
    name=${found[0]}
    sed "s|$prefix$placeholder|$name|" "$layout" > "$layout.new"
    mv "$layout.new" "$layout"
  fi
  [[ -e $DISK_BY_ID/$name ]] || die "$DISK_BY_ID/$name is not attached"
  printf '%s\n' "$name"
}

generate_hardware_config() {
  local hardware=$checkout/machines/hardware/$TARGET_HOST.nix
  # shellcheck disable=SC2024 # the nixos user owns the checkout
  sudo nixos-generate-config --no-filesystems --show-hardware-config > "$hardware.new"
  mv "$hardware.new" "$hardware"
  alejandra --quiet "$hardware"
}

wait_for_key() {
  [[ -s $KEY_FILE ]] && return
  cat << EOF

The sops age key comes from the Mac. On the Mac, run:

  op item get "sops nixos pq" --vault Personal --fields password --reveal |
    ssh -o IdentityAgent=~/.1password/agent.sock -o UserKnownHostsFile=/dev/null \\
      nixos@$TARGET_HOST-installer.local install-$TARGET_HOST receive-key

ssh shows a fingerprint. Answer yes only if it is exactly:

  $(ssh-keygen -lf "$HOST_KEY_FILE")

If $TARGET_HOST-installer.local does not resolve, use one of these addresses:

$(ip -brief address show scope global)

Waiting for the key...
EOF
  until [[ -s $KEY_FILE ]]; do
    sleep 2
  done
  echo "Key received."
}

confirm_erase() {
  local target=$1 answer
  echo
  lsblk --output NAME,SIZE,MODEL,SERIAL,MOUNTPOINTS "$target" || true
  read -r -p "Everything on $target will be erased. Type $TARGET_HOST to continue: " answer
  [[ $answer == "$TARGET_HOST" ]] || die "aborted; nothing was erased"
}

attach_history() {
  mv "$history/.git" "$checkout/.git"
  if ! git -C "$checkout" reset --quiet "$CONFIG_REV" 2> /dev/null; then
    echo "Commit $CONFIG_REV is not on GitHub; the checkout is based on the default branch instead." >&2
    git -C "$checkout" reset --quiet
  fi
}

install_host() {
  local disk home=$MOUNT_ROOT/home/$TARGET_USER

  step "Checking the internet connection"
  ensure_network

  step "Preparing the configuration"
  prepare_checkout
  disk=$(find_disk)
  echo "Target drive: $disk"
  generate_hardware_config

  step "Evaluating $TARGET_HOST (nothing is erased yet)"
  nix eval --raw "$checkout#nixosConfigurations.$TARGET_HOST.config.system.build.toplevel.drvPath" > /dev/null

  step "Fetching the sops age key"
  wait_for_key

  confirm_erase "$DISK_BY_ID/$disk"

  step "Partitioning; set the new disk passphrase when asked"
  # sudo may reset PATH, which holds the wrapper's disko.
  sudo "$(command -v disko)" --yes-wipe-all-disks --mode destroy,format,mount --root-mountpoint "$MOUNT_ROOT" "$layout"

  step "Installing $TARGET_HOST"
  sudo install -d -m 0700 "$MOUNT_ROOT/var/lib/sops-nix"
  sudo install -m 0600 -o root -g root "$KEY_FILE" "$MOUNT_ROOT/var/lib/sops-nix/key.txt"
  sudo nixos-install --root "$MOUNT_ROOT" --no-root-passwd --flake "$checkout#$TARGET_HOST"

  step "Copying the checkout and the user age key"
  attach_history
  sudo install -d -m 0700 "$home"
  sudo cp -a "$checkout" "$home/nix-config"
  sudo install -D -m 0600 "$KEY_FILE" "$home/.config/sops/age/keys.txt"
  sudo nixos-enter --root "$MOUNT_ROOT" -c \
    "chown $TARGET_USER: /home/$TARGET_USER && chown -R $TARGET_USER: /home/$TARGET_USER/nix-config /home/$TARGET_USER/.config"
  rm -f "$KEY_FILE"

  step "Done. Run 'reboot' and remove the stick when the screen goes dark."
}

case "${1:-}" in
  "") install_host ;;
  receive-key) receive_key ;;
  *) die "usage: install-$TARGET_HOST [receive-key]" ;;
esac
