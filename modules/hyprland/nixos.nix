{
  inputs,
  pkgs,
  lib,
  config,
  hostRecord,
  ...
}: let
  cfg = config.custom.hyprland;
in {
  options.custom.hyprland = {
    enable = lib.mkEnableOption "Hyprland with greetd";
    shell = lib.mkOption {
      type = lib.types.enum ["waybar" "noctalia" "quickshell"];
      default = "waybar";
      description = "Desktop stack. Quickshell replaces only the Noctalia bar, keeping its panels and services.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.hyprland = {
      enable = true;
      package = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.hyprland;
      portalPackage = inputs.hyprland.packages.${pkgs.stdenv.hostPlatform.system}.xdg-desktop-portal-hyprland;
      withUWSM = true;
      xwayland.enable = true;
    };

    # Without its own service hyprlock falls back to `su`, whose pam_fprintd
    # runs before pam_unix: a typed password waits on a fingerprint verify that
    # suspend breaks, hanging unlock after lid close. Hyprlock's native
    # fingerprint auth (hyprlock.conf) runs alongside the password instead.
    security.pam.services.hyprlock = lib.mkIf hostRecord.lockScreen {
      fprintAuth = false;
    };

    services.greetd = {
      enable = true;
      settings = {
        default_session = {
          command = "${pkgs.tuigreet}/bin/tuigreet --time --remember --cmd 'uwsm start hyprland-uwsm.desktop'";
          user = "greeter";
        };
      };
    };
  };
}
