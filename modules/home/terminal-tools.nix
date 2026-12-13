{
  inputs,
  isDarwin,
  lib,
  pkgs,
  ...
}: let
  inherit (pkgs.stdenv.hostPlatform) system;
  loggle = inputs.loggle.packages.${system}.default;
  linrex = inputs.linrex.packages.${system}.default;

  # https://github.com/sharkdp/bat/issues/1145
  manpager = pkgs.writeShellScriptBin "manpager" ''
    col -bx | ${pkgs.bat}/bin/bat -l man -p --paging=always
  '';
in {
  imports = [inputs.nix-index-database.homeModules.nix-index];

  programs = {
    nix-index.enable = true;
    nix-index-database.comma.enable = true;
  };

  home.sessionVariables = {
    PAGER = "less -FirSwX";
    MANPAGER = "${manpager}/bin/manpager";
    MANROFFOPT = "-c";
  };

  home.packages =
    [
      # Loggle 0.2.0 still selects its only build input via stdenv.isDarwin.
      (loggle.overrideAttrs (lib.optionalAttrs (loggle.version == "0.2.0") {
        buildInputs = lib.optional pkgs.stdenv.hostPlatform.isDarwin pkgs.libiconv;
      }))
      # Nixpkgs 26.11 makes aws-lc-sys link against the system library.
      (linrex.overrideAttrs (old: {
        nativeBuildInputs = (old.nativeBuildInputs or []) ++ [pkgs.pkg-config];
        buildInputs = (old.buildInputs or []) ++ [pkgs.aws-lc];
      }))
      # File navigation & search
      pkgs.bat
      pkgs.eza
      pkgs.tree
      pkgs.fzf
      pkgs.ripgrep
      pkgs.fd
      pkgs.yazi
      pkgs.jq
      pkgs.uv

      # Network & remote access
      pkgs.autossh
      pkgs.mosh
      pkgs.rsync
      pkgs.sshfs
      pkgs.wakeonlan

      # GnuPG is supplied by Homebrew on Darwin alongside pinentry-mac.
    ]
    ++ lib.optional (!isDarwin) pkgs.gnupg
    ++ [
      pkgs.lazydocker

      # System utilities
      pkgs.fastfetch
      pkgs.btop
      pkgs.nh
      pkgs.cmatrix

      # Compression & file tools
      pkgs.zip
      pkgs.unzip

      # Linting & validation
      pkgs.glow
      pkgs.python313Packages.mkdocs
      pkgs.python313Packages.mkdocs-material
      pkgs.python313Packages.mkdocs-mermaid2-plugin
      pkgs.python313Packages.pymdown-extensions

      # Security & secrets
      pkgs.bitwarden-cli
      pkgs.ngrok
    ]
    # Darwin uses 1Password's signed Homebrew CLI for desktop-app integration.
    ++ lib.optionals (!isDarwin) [pkgs._1password-cli pkgs.xdg-utils];
}
