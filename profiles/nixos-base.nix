# Shared by every NixOS role profile; not a role itself.
_: {
  imports = [
    ../modules/agents/cliproxyapi/nixos.nix
    ../modules/fleet/nixos.nix
    ../modules/fleet/system.nix
    ../modules/hjem/system.nix
    ../modules/nixos/linux-base.nix
    ../modules/nixos/nix-settings.nix
    ../modules/terminal/shells/system.nix
    ../modules/security/sops/nixos.nix
    ../modules/security/user-account/nixos.nix
  ];
}
