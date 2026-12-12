# NixOS side of the Wayland desktop: audio, graphics, portals and the groups
# a seat user needs. Hyprland itself is modules/hyprland/nixos.nix.
{
  currentSystemUser,
  pkgs,
  ...
}: {
  hardware.graphics.enable = true;
  programs.dconf.enable = true;

  # Hyprland's autostart launches blueman-applet and LibrePods.
  hardware.bluetooth.enable = true;

  # AirPods noise control, battery and ear detection. The module installs a
  # cap_net_admin wrapper that only the librepods group may run.
  programs.librepods.enable = true;

  # RTK for real-time priority management (needed for PipeWire and audio)
  security.rtkit.enable = true;
  # Polkit for privilege prompts (desktop authentication agent)
  security.polkit.enable = true;

  services = {
    blueman.enable = true;
    # Crypt and Bridge need both greetd's PAM unlock and the D-Bus password
    # prompt for fingerprint-only logins, which supply no password to PAM.
    gnome.gnome-keyring.enable = true;
    gvfs.enable = true;
    mullvad-vpn = {
      enable = true;
      package = pkgs.mullvad-vpn;
      enableExcludeWrapper = false;
    };

    pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;

      # AirPods only send play/pause/skip taps to a host exposing an AVRCP
      # player. Do not also run mpris-proxy: it conflicts with this.
      wireplumber.extraConfig."51-bluez-avrcp" = {
        "monitor.bluez.properties"."bluez5.dummy-avrcp-player" = true;
      };

      extraConfig.pipewire."99-high-res" = {
        "context.properties" = {
          "default.clock.rate" = 48000;
          "default.clock.allowed-rates" = [44100 48000 88200 96000 176400 192000 352800 384000];
        };
      };
    };

    keyd = {
      enable = true;
      keyboards.default = {
        ids = ["*"];
        settings = {
          "hyper:C-S-A-M" = {};
          main = {
            capslock = "overload(hyper, esc)";
          };
        };
      };
    };
  };

  xdg.portal = {
    enable = true;
    extraPortals = [pkgs.xdg-desktop-portal-gtk];
    config.common.default = ["hyprland" "gtk"];
  };

  users.users.${currentSystemUser}.extraGroups = ["seat" "input" "video" "librepods"];

  environment = {
    # libinput only pairs disable-while-typing with internal keyboards; without
    # this quirk, keyd's virtual keyboard disables palm rejection on laptops.
    etc."libinput/local-overrides.quirks".text = ''
      [keyd virtual keyboard]
      MatchUdevType=keyboard
      MatchName=keyd*keyboard
      AttrKeyboardIntegration=internal
    '';
    systemPackages = [pkgs.helium];
    sessionVariables.NIXOS_OZONE_WL = "1";
  };
}
