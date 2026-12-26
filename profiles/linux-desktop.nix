# Hyprland desktop on top of a NixOS role profile; selected by a host's
# `linuxDesktop` capability (harry).
_: {
  imports = [
    ../modules/desktop/hyprland/nixos.nix
    ../modules/desktop/linux-desktop/nixos.nix
  ];

  custom.hyprland.enable = true;

  home-manager.sharedModules = [
    ./desktop.nix
    ../modules/desktop/hex.nix
    ../modules/desktop/hyprland/home.nix
    ../modules/desktop/linux-desktop/home.nix
    ../modules/security/onepassword/home.nix
  ];
}
