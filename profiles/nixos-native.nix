# Physical NixOS hosts share the login and networking setup. WSL uses
# nixos-base directly and supplies its own user age identity.
_: {
  imports = [
    ./nixos-base.nix
    ../modules/agents/agent-tools/nixos.nix
    ../modules/nixos/keyboard.nix
    ../modules/nixos/networking.nix
    ../modules/security/onepassword/nixos.nix
    ../modules/security/ssh/nixos.nix
    ../modules/security/user-account/sops-password.nix
  ];

  custom.sops.keySource = "host";
}
