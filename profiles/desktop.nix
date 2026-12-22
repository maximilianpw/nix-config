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
    ../modules/cua-driver/home.nix
    ../modules/himalaya/home.nix
    ../modules/home/fonts.nix
    ../modules/home/vicinae.nix
  ];

  home.packages = [roamClient];
  home.file."Applications/Pi Roam.command" = lib.mkIf isDarwin {
    source = lib.getExe roamClient;
  };

  custom.deadbolt.desktop.enable = true;
}
