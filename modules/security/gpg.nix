{
  isDarwin,
  isLinuxDesktop,
  pkgs,
  lib,
  ...
}: {
  # Nix owns GnuPG on Linux. On Darwin the binaries and pinentry-mac are
  # intentionally owned together by Homebrew (modules/desktop/macos/homebrew.nix), and
  # its agent policy is users/maxpw/files/managed-darwin/.gnupg/gpg-agent.conf.
  programs.gpg.enable = !isDarwin;

  services.gpg-agent = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    enable = true;
    pinentry.package =
      if isLinuxDesktop
      then pkgs.pinentry-gnome3
      else pkgs.pinentry-curses;

    # cache the keys forever so we don't get asked for a password
    defaultCacheTtl = 31536000;
    maxCacheTtl = 31536000;
  };
}
