# Home Manager modules shared by the macOS and Wayland desktops.
_: {
  imports = [
    ../modules/cua-driver/home.nix
    ../modules/himalaya/home.nix
    ../modules/home/fonts.nix
    ../modules/home/vicinae.nix
  ];

  custom.deadbolt.desktop.enable = true;
}
