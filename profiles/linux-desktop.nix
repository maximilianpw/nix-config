# Hyprland desktop on top of a NixOS role profile; selected by a host's
# `linuxDesktop` capability (harry).
_: {
  imports = [
    ../modules/desktop/linux/hyprland/nixos.nix
    ../modules/desktop/linux/nixos.nix
  ];

  custom.hyprland.enable = true;

  home-manager.sharedModules = [
    ./desktop.nix
    ../modules/desktop/linux/hex.nix
    ../modules/desktop/linux/hyprland/home.nix
    ../modules/desktop/linux/home.nix
    ../modules/security/onepassword/home.nix
  ];
}
