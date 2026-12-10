# Installer ISO for a Disko-partitioned host (harry): `nix build .#harry-installer-iso`.
# It carries only public data, a snapshot of this repository and the operator's
# SSH public key, because the stick is unencrypted and the image sits in a
# world-readable store. The sops age key is piped in over SSH during the
# install (`install-<host> receive-key`) and stays in RAM until it is copied
# onto the encrypted disk.
{
  lib,
  modulesPath,
  pkgs,
  inputs,
  installTarget,
  operatorKey,
  repository,
  ...
}: let
  inherit (installTarget) name;
  keyDir = "/run/install-${name}";
  installCommand = pkgs.writeShellApplication {
    name = "install-${name}";
    runtimeInputs = [
      inputs.disko.packages.${pkgs.stdenv.hostPlatform.system}.disko
      pkgs.age
      pkgs.alejandra
      pkgs.coreutils
      pkgs.curl
      pkgs.git
      pkgs.gnused
      pkgs.iproute2
      pkgs.openssh
      pkgs.util-linux
    ];
    text = ''
      export TARGET_HOST=${name}
      export TARGET_USER=${installTarget.user}
      export CONFIG_SNAPSHOT=${repository.source}
      export CONFIG_REV=${repository.rev}
      export REPO_URL=${repository.url}
      export KEY_FILE=${keyDir}/age-key.txt
      export WORK_DIR="$HOME/install-${name}"
      export DISK_BY_ID=/dev/disk/by-id
      export MOUNT_ROOT=/mnt
      export HOST_KEY_FILE=/etc/ssh/ssh_host_ed25519_key.pub
      exec ${lib.getExe pkgs.bash} ${./install-host.sh} "$@"
    '';
  };
in {
  imports = [
    # The newest kernel: Panther Lake Wi-Fi and graphics need it, and it
    # removes the LTS/latest choice from the boot menu.
    "${modulesPath}/installer/cd-dvd/installation-cd-minimal-new-kernel-no-zfs.nix"
    # The LUKS passphrase is typed with the same layout as at every boot.
    ../nixos/keyboard.nix
  ];

  image.baseName = lib.mkForce "${name}-installer";
  networking.hostName = "${name}-installer";
  environment.systemPackages = [installCommand];

  nix.settings = {
    experimental-features = ["nix-command" "flakes"];
    # Trust the caches the target trusts, so Hyprland is not built from source.
    inherit (installTarget.config.nix.settings) substituters trusted-public-keys;
  };

  # Key-only SSH for the operator's Mac; the image's empty passwords stay
  # console-only.
  users.users.nixos.openssh.authorizedKeys.keys = [operatorKey];
  systemd.tmpfiles.rules = ["d ${keyDir} 0700 nixos users -"];

  services = {
    openssh.settings = {
      PermitRootLogin = lib.mkForce "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      AllowUsers = ["nixos"];
    };
    # Publishes <host>-installer.local so the Mac needs no IP address.
    avahi = {
      enable = true;
      nssmdns4 = true;
      publish = {
        enable = true;
        addresses = true;
      };
    };
    getty.helpLine = lib.mkForce ''

      Keyboard: Colemak-DH (`sudo loadkeys us` for QWERTY).
      To install ${name}, run:  install-${name}
    '';
  };
}
