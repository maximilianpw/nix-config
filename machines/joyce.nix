{
  homelab,
  pkgs,
  ...
}: {
  networking = {
    hostName = "joyce";
    computerName = "joyce";
  };

  # Note: ../modules/nixos/nix-settings.nix is intentionally NOT imported here.
  # With `nix.enable = false` (Determinate manages the daemon), nix-darwin
  # ignores `nix.settings`, so caches/trusted-users must go through
  # Determinate's /etc/nix/nix.custom.conf instead (see environment.etc below).

  # Set in Sept 2024 as part of the macOS Sequoia release.
  system.stateVersion = 6;

  # This makes it work with the Determinate Nix installer
  ids.gids.nixbld = 30000;

  nix = {
    # We use the determinate-nix installer which manages Nix for us,
    # so we don't want nix-darwin to do it.
    enable = false;
  };

  environment = {
    # Determinate Nix includes this file from its generated /etc/nix/nix.conf.
    # This is the only way to get settings into the daemon while nix.enable = false.
    # One-time migration: if activation complains the file already exists, run
    #   sudo mv /etc/nix/nix.custom.conf /etc/nix/nix.custom.conf.before-nix-darwin
    etc."nix/nix.custom.conf".text = ''
      trusted-users = root max-vev
      extra-substituters = https://devenv.cachix.org https://maximilianpw.cachix.org https://cache.numtide.com
      extra-trusted-public-keys = devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw= maximilianpw.cachix.org-1:RgUBJCLYTHNEeg67Pht2cf6VGG2NQnyxmn6jTCU+TsA= niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=
      # Aikido Device Protection intercepts TLS with a local CA that only the
      # keychain bundle Determinate generates contains. Fetchers that honour
      # NIX_SSL_CERT_FILE (Go modules, fetchurl, git) would otherwise get the
      # nixpkgs cacert bundle and fail with "certificate signed by unknown authority".
      extra-experimental-features = configurable-impure-env
      impure-env = NIX_SSL_CERT_FILE=/etc/nix/macos-keychain.crt
      # Export the CLI's and daemon's traces to Kim's Tempo (Determinate Nix
      # 3.23.0+); Nix appends /v1/traces. Export failures never fail a command.
      otlp = true
      otlp-endpoint = ${homelab.privateUrl "tempo"}
    '';

    systemPackages = [
      pkgs.cachix
    ];
  };
}
