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
    # systemd lifts the device timeout for the LUKS mapping but not for the LVM
    # volumes on it, so a passphrase typed after 90 s failed /dev/pool/root and
    # dropped into the emergency shell (and would skip hibernation resume).
    initrd.systemd.settings.Manager.DefaultDeviceTimeoutSec = "infinity";
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
  };

  # The ambient light sensor drives the panel backlight; wluma learns from
  # manual brightness changes and adjusts to screen content too.
  home-manager.sharedModules = [
    {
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
