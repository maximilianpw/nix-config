# Apple Silicon workstation (joyce): Homebrew-managed GUI apps, Determinate
# Nix, CLIProxyAPI as a client of Kim's public endpoint.
_: {
  imports = [
    ../modules/cliproxyapi/darwin.nix
    ../modules/darwin/homebrew.nix
    ../modules/darwin/macos-defaults.nix
    ../modules/fleet/system.nix
    ../modules/hjem/system.nix
    ../modules/hjem/darwin.nix
    ../modules/rex/darwin.nix
    ../modules/shells/system.nix
    ../modules/sops/darwin.nix
    ../modules/t3code/darwin.nix
    ../modules/user-account/darwin.nix
  ];

  home-manager.sharedModules = [
    ./desktop.nix
    ../modules/home/aikido.nix
    ../modules/home/darwin-apps.nix
    ../modules/rex/home.nix
    ../modules/home/spaceman.nix
    {custom.herdr.rexWatch.enable = true;}
  ];
}
