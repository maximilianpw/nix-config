# Portable NixOS workstation (harry): the Hyprland desktop comes from the
# host's linuxDesktop capability; this adds laptop power handling, a sops
# login password, and the system secrets desktop Home Manager modules read.
_: {
  imports = [
    ./nixos-native.nix
    ../modules/desktop/linux/laptop.nix
    ../modules/security/tpm-keyring/nixos.nix
  ];

  # Leave CPU and memory headroom for interactive work during builds.
  nix.settings = {
    max-jobs = 2;
    cores = 4;
  };

  home-manager.sharedModules = [
    {services.poweralertd.enable = true;}
  ];
}
