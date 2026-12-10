#!/usr/bin/env bash
# Exercises install-host.sh with stubbed system commands: key validation, drive
# detection, the erase confirmation, and the order of destructive steps.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
test_root=$(mktemp -d)
trap 'chmod -R u+w "$test_root"; rm -rf "$test_root"' EXIT

command -v age-keygen > /dev/null || {
  echo "age-keygen not on PATH; run inside 'nix develop'" >&2
  exit 1
}

export CALL_LOG=$test_root/calls
stubs=$test_root/bin
mkdir -p "$stubs"
for command in curl nmtui sudo nixos-generate-config alejandra nix lsblk disko install nixos-install cp nixos-enter ssh-keygen ip sleep; do
  # shellcheck disable=SC2016 # $* and $CALL_LOG expand when the stub runs
  printf '#!%s\nprintf "%%s\\n" "%s $*" >> "$CALL_LOG"\n' "$BASH" "$command" > "$stubs/$command"
done
# sudo runs the stubbed command; cp still copies so the checkout exists.
printf '#!%s\n"$@"\n' "$BASH" >> "$stubs/sudo"
printf 'exec /bin/cp "$@"\n' >> "$stubs/cp"
printf 'echo "{ hardware = true; }"\n' >> "$stubs/nixos-generate-config"
cat > "$stubs/git" << EOF
#!$BASH
printf '%s\n' "git \$*" >> "\$CALL_LOG"
if [[ \$1 == clone ]]; then mkdir -p "\${!#}/.git"; fi
if [[ \$* == *"reset --quiet deadbeef"* ]]; then exit "\${RESET_STATUS:-0}"; fi
EOF
chmod +x "$stubs"/*
export PATH=$stubs:$PATH

identity=$test_root/identity.txt
age-keygen -o "$identity" 2> /dev/null
other_identity=$test_root/other.txt
age-keygen -o "$other_identity" 2> /dev/null

snapshot=$test_root/snapshot
mkdir -p "$snapshot/machines/hardware"
printf 'keys:\n  - &admin_max %s\n  - &kim age1other\n' "$(age-keygen -y "$identity")" > "$snapshot/.sops.yaml"
cat > "$snapshot/machines/hardware/harry-disko.nix" << 'EOF'
{
  disko.devices.disk.main = {
    device = "/dev/disk/by-id/nvme-Samsung_SSD_990_EVO_Plus_2TB_REPLACE-WITH-SERIAL";
  };
}
EOF
echo '{ placeholder = true; }' > "$snapshot/machines/hardware/harry.nix"
chmod -R a-w "$snapshot"

export TARGET_HOST=harry TARGET_USER=maxpw CONFIG_SNAPSHOT=$snapshot CONFIG_REV=deadbeef
export REPO_URL=https://example.invalid/nix-config.git
export KEY_FILE=$test_root/run/age-key.txt WORK_DIR=$test_root/work
export DISK_BY_ID=$test_root/by-id MOUNT_ROOT=$test_root/mnt HOST_KEY_FILE=$test_root/host.pub
# nixos-install creates the home directory; the install stub does not.
mkdir -p "$test_root/run" "$DISK_BY_ID" "$MOUNT_ROOT/home/maxpw"
install_host() { bash "$here/install-host.sh" "$@"; }
expect_failure() {
  local message=$1
  shift
  if "$@" > "$test_root/out" 2>&1; then
    echo "unexpected success: $*" >&2
    exit 1
  fi
  grep -qF "$message" "$test_root/out" || {
    echo "missing '$message' in:" >&2
    cat "$test_root/out" >&2
    exit 1
  }
}

# receive-key accepts only the admin identity named in .sops.yaml.
expect_failure "not the sops admin key" install_host receive-key < "$other_identity"
expect_failure "not an age identity" install_host receive-key <<< "not a key"
test ! -e "$KEY_FILE"
test -z "$(find "$test_root/run" -mindepth 1)"
install_host receive-key < "$identity" > /dev/null
cmp "$identity" "$KEY_FILE"
test "$(stat -c %a "$KEY_FILE" 2> /dev/null || stat -f %Lp "$KEY_FILE")" = 600
expect_failure "usage:" install_host bogus

# Drive detection ignores namespace and partition links and refuses ambiguity.
expect_failure "found 0: none" install_host < /dev/null
for link in _1 -part1 -part2 S7U7NJ0X123456A; do
  touch "$DISK_BY_ID/nvme-Samsung_SSD_990_EVO_Plus_2TB_$link"
done
touch "$DISK_BY_ID/nvme-Samsung_SSD_990_EVO_Plus_2TB_S7U7NJ0X999999B"
expect_failure "found 2" install_host < /dev/null
rm "$DISK_BY_ID/nvme-Samsung_SSD_990_EVO_Plus_2TB_S7U7NJ0X999999B"

# A wrong confirmation stops before anything destructive.
: > "$CALL_LOG"
expect_failure "nothing was erased" install_host <<< "yes"
grep -q '^disko' "$CALL_LOG" && {
  echo "disko ran without confirmation" >&2
  exit 1
}
grep -qF 'nix eval --raw '"$WORK_DIR"'/nix-config#nixosConfigurations.harry' "$CALL_LOG"

# The confirmed run records the serial and runs each step in order.
: > "$CALL_LOG"
RESET_STATUS=1 install_host <<< "harry" > "$test_root/out" 2>&1 || {
  cat "$test_root/out" >&2
  exit 1
}
grep -qF 'is not on GitHub' "$test_root/out"
checkout=$WORK_DIR/nix-config
grep -qF '"/dev/disk/by-id/nvme-Samsung_SSD_990_EVO_Plus_2TB_S7U7NJ0X123456A"' \
  "$checkout/machines/hardware/harry-disko.nix"
grep -qF 'hardware = true' "$checkout/machines/hardware/harry.nix"
test -d "$checkout/.git"
test ! -e "$KEY_FILE"
grep -E '^(git|nix|disko|install|nixos-install|nixos-enter|alejandra)' "$CALL_LOG" \
  | sed "s|$test_root|ROOT|g" > "$test_root/actual"
cat > "$test_root/expected" << 'EOF'
git clone --quiet --no-checkout https://example.invalid/nix-config.git ROOT/work/history
nixos-generate-config --no-filesystems --show-hardware-config
alejandra --quiet ROOT/work/nix-config/machines/hardware/harry.nix
nix eval --raw ROOT/work/nix-config#nixosConfigurations.harry.config.system.build.toplevel.drvPath
disko --yes-wipe-all-disks --mode destroy,format,mount --root-mountpoint ROOT/mnt ROOT/work/nix-config/machines/hardware/harry-disko.nix
install -d -m 0700 ROOT/mnt/var/lib/sops-nix
install -m 0600 -o root -g root ROOT/run/age-key.txt ROOT/mnt/var/lib/sops-nix/key.txt
nixos-install --root ROOT/mnt --no-root-passwd --flake ROOT/work/nix-config#harry
git -C ROOT/work/nix-config reset --quiet deadbeef
git -C ROOT/work/nix-config reset --quiet
install -d -m 0700 ROOT/mnt/home/maxpw
install -D -m 0600 ROOT/run/age-key.txt ROOT/mnt/home/maxpw/.config/sops/age/keys.txt
nixos-enter --root ROOT/mnt -c chown maxpw: /home/maxpw && chown -R maxpw: /home/maxpw/nix-config /home/maxpw/.config
EOF
diff -u "$test_root/expected" "$test_root/actual"

echo "install-host tests passed"
