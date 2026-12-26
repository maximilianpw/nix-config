# Nix-packaged GUI apps both desktops install. The macOS builds must meet the
# rules in macos/darwin-apps.nix, which also covers moving an app off Homebrew.
{pkgs, ...}: {
  home.packages = [
    pkgs.obsidian
    pkgs.opencode2-desktop
    pkgs.t3code
  ];
}
