{pkgs, ...}: {
  programs = {
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
    mise = {
      enable = true;
      enableBashIntegration = true;
      enableFishIntegration = true;
      enableZshIntegration = true;
      globalConfig.settings.node.compile = false;
    };
  };
  # Migrate the former chezmoi-owned file to programs.mise on first activation.
  xdg.configFile."mise/config.toml".force = true;

  # Nix owns runtimes and shell configuration; Vite+ only manages its own data.
  home.sessionVariables = {
    VP_NODE_MANAGER = "no";
    VP_PM_MANAGER = "no";
    VP_SELF_SETUP_NO_MODIFY_PATH = "1";
  };

  home.packages = [
    # Programming languages & runtimes
    pkgs.nodejs_24
    pkgs.pnpm
    pkgs.bun
    pkgs.vite-plus # Global vp/vpx/vpr CLI; projects can pin their own toolchain
    pkgs.python3
    # Rust via fenix (stable, project flakes provide full toolchains)
    (pkgs.fenix.stable.withComponents [
      "cargo"
      "clippy"
      "rustc"
      "rustfmt" # conform formats Rust via the rustfmt binary
    ])
    pkgs.deno
    pkgs.lua

    # Shared editor tooling. Keep these on the normal PATH so Neovim, Zed,
    # Jujutsu hooks, and terminal workflows all resolve the same binaries.
    pkgs.biome
    pkgs.clang-tools
    pkgs.eslint
    # Projects pin current oxlint; stable's lags far enough to reject their
    # configs, and Neovim falls back to this binary outside a project.
    pkgs.unstable.oxlint
    # Neovim's zero-config formatter for web filetypes (~/.oxfmtrc.json).
    pkgs.unstable.oxfmt
    pkgs.prettier
    pkgs.prettierd
    pkgs.ruff
    pkgs.shfmt
    pkgs.stylua
    pkgs.taplo

    # Build tools & dependencies
    pkgs.gnumake
    pkgs.alejandra

    # Databases & tools
    pkgs.mongosh

    # Cloud & infrastructure
    pkgs.terraform
    pkgs.awscli2
    pkgs.graphite-cli

    # Dev tools
    pkgs.ast-grep
    pkgs.sops
  ];
}
