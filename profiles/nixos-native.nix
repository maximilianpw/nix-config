# Physical NixOS hosts share the login and networking setup. WSL uses
# nixos-base directly and supplies its own user age identity.
_: {
  imports = [
    ./nixos-base.nix
    ../modules/agent-tools/nixos.nix
    ../modules/himalaya/nixos.nix
    ../modules/nixos/keyboard.nix
    ../modules/nixos/networking.nix
    ../modules/onepassword/nixos.nix
    ../modules/ssh/nixos.nix
    ../modules/user-account/sops-password.nix
  ];

  custom.sops.keySource = "host";
}
