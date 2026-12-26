# Apple Silicon workstation (joyce): Homebrew-managed GUI apps, Determinate
# Nix, CLIProxyAPI as a client of Kim's public endpoint.
_: {
  imports = [
    ../modules/agents/cliproxyapi/darwin.nix
    ../modules/darwin/homebrew.nix
    ../modules/darwin/macos-defaults.nix
    ../modules/fleet/system.nix
    ../modules/hjem/system.nix
    ../modules/hjem/darwin.nix
    ../modules/terminal/rex/darwin.nix
    ../modules/terminal/shells/system.nix
    ../modules/security/sops/darwin.nix
    ../modules/agents/t3code/darwin.nix
    ../modules/security/user-account/darwin.nix
  ];

  home-manager.sharedModules = [
    ./desktop.nix
    ../modules/security/aikido.nix
    ../modules/desktop/darwin-apps.nix
    ../modules/desktop/spaceman.nix
  ];
}
