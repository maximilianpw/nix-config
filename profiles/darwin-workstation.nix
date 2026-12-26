# Apple Silicon workstation (joyce): Homebrew-managed GUI apps, Determinate
# Nix, CLIProxyAPI as a client of Kim's public endpoint.
_: {
  imports = [
    ../modules/agents/cliproxyapi/darwin.nix
    ../modules/desktop/macos/homebrew.nix
    ../modules/desktop/macos/macos-defaults.nix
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
    ../modules/desktop/macos/aikido.nix
    ../modules/desktop/macos/darwin-apps.nix
    ../modules/desktop/macos/spaceman.nix
  ];
}
