# Home Manager modules shared by the macOS and Wayland desktops.
{
  isDarwin,
  lib,
  pkgs,
  ...
}: let
  roamClient = pkgs.callPackage ../packages/pi-roam-client.nix {target = "kim";};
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
