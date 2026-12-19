# Framework Laptop 13 Pro (Intel Core Ultra Series 3 / Panther Lake).
# lib/hosts.nix adds nixos-hardware's framework-intel-core-ultra-series3
# (fwupd, fprintd, iio sensors, EC tooling); laptop policy is in
# modules/nixos/laptop.nix.
{pkgs, ...}: {
  imports = [
    ./hardware/harry.nix
    ./hardware/harry-disko.nix
    ../modules/nixos/framework-13-pro-audio.nix
    ../modules/framework-pcrlock/nixos.nix
  ];

  networking.hostName = "harry";

  environment.systemPackages = [pkgs.sbctl];

  boot = {
    # Framework's NixOS guide asks for the newest kernel rather than the LTS:
    # Panther Lake graphics and power-management fixes land there first.
    kernelPackages = pkgs.linuxPackages_latest;
    # systemd lifts the device timeout for the LUKS mapping but not for the LVM
    # volumes on it, so a passphrase typed after 90 s failed /dev/pool/root and
    # dropped into the emergency shell (and would skip hibernation resume).
    initrd.systemd.settings.Manager.DefaultDeviceTimeoutSec = "infinity";
    # Try the TPM token when enrolled, otherwise prompt for the LUKS passphrase.
    initrd.luks.devices.cryptroot.crypttabExtraOpts = ["tpm2-device=auto"];
    loader.efi.canTouchEfiVariables = true;
    # Lanzaboote owns systemd-boot. Run sbctl create-keys before the first
    # switch; firmware enrollment is a separate step after verifying signatures.
    lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
      settings.editor = false;
      configurationLimit = 4; # Maximum supported by Lanzaboote's PCR 4 policy.
      measuredBoot = {
        enable = true;
        # Firmware, signed boot chain and Secure Boot policy. Enroll LUKS
        # manually only after verifying all three measurements on the laptop.
        pcrs = [0 4 7];
      };
    };
  };

  home-manager.sharedModules = [
    {
      # Rex keys its saved Tailscale identity by this name, independently of tailscaled.
      services.rex.tailscale = {
        enable = true;
        hostname = "harry-rex";
      };

      # The ambient light sensor drives the panel backlight; wluma learns from
      # manual brightness changes and adjusts to screen content too.
      services.wluma = {
        enable = true;
        settings = {
          als.iio = {
            path = "/sys/bus/iio/devices";
            thresholds = {
              "0" = "night";
              "20" = "dark";
              "80" = "dim";
              "250" = "normal";
              "500" = "bright";
              "800" = "outdoors";
            };
          };
          output.backlight = [
            {
              name = "eDP-1";
              path = "/sys/class/backlight/intel_backlight";
              capturer = "wayland";
            }
          ];
        };
      };
    }
  ];

  # Keep the Tailscale/MagicDNS identity aligned with the system hostname.
  services.tailscale.extraSetFlags = ["--hostname=harry"];

  # Keep the stateVersion at the initial install release; don't bump later.
  system.stateVersion = "26.05";
}
