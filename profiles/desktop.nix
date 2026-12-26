# Home Manager modules shared by the macOS and Wayland desktops.
{
  homelab,
  isDarwin,
  lib,
  pkgs,
  ...
}: let
  roamClient = pkgs.callPackage ../packages/pi-roam-client.nix {
    url = "${homelab.endpoints.roam.url}/";
  };
in {
  imports = [
    ../modules/agents/cua-driver/home.nix
    ../modules/desktop/apps.nix
    ../modules/desktop/fonts.nix
    ../modules/desktop/vicinae.nix
  ];

  home.packages = [roamClient];
  home.file."Applications/Pi Roam.command" = lib.mkIf isDarwin {
    source = lib.getExe roamClient;
  };

  custom.deadbolt.desktop.enable = true;
}
