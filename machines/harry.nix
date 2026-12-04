# Framework Laptop 13 Pro (Intel Core Ultra Series 3 / Panther Lake).
# lib/hosts.nix adds nixos-hardware's framework-intel-core-ultra-series3
# (fwupd, fprintd, iio sensors, EC tooling); laptop policy is in
# modules/nixos/laptop.nix.
{pkgs, ...}: {
  imports = [
    ./hardware/harry.nix
    ./hardware/harry-disko.nix
  ];

  networking.hostName = "harry";

  boot = {
    # Framework's NixOS guide asks for the newest kernel rather than the LTS:
    # Panther Lake graphics and power-management fixes land there first.
    kernelPackages = pkgs.linuxPackages_latest;
    # systemd initrd: a single LUKS prompt and room for TPM2/FIDO2 unlock later.
    initrd.systemd.enable = true;
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };

  # Keep the Tailscale/MagicDNS identity aligned with the system hostname.
  services.tailscale.extraSetFlags = ["--hostname=harry"];

  # Keep the stateVersion at the initial install release; don't bump later.
  system.stateVersion = "26.05";
}
