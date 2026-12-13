# Portable NixOS workstation (harry): the Hyprland desktop comes from the
# host's linuxDesktop capability; this adds laptop power handling, a sops
# login password, and the system secrets desktop Home Manager modules read.
_: {
  imports = [
    ./nixos-base.nix
    ../modules/agent-tools/nixos.nix
    ../modules/himalaya/nixos.nix
    ../modules/nixos/keyboard.nix
    ../modules/nixos/laptop.nix
    ../modules/nixos/networking.nix
    ../modules/onepassword/nixos.nix
    ../modules/ssh/nixos.nix
    ../modules/user-account/sops-password.nix
  ];

  custom.sops.keySource = "host";

  home-manager.sharedModules = [
    {services.poweralertd.enable = true;}
  ];
}
