{
  description = "NixOS & Nix-Darwin configuration by @maximilianpw";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    # Nix packaging was added after v0.1.7; keep its Python 3.14 package set.
    jj-stack.url = "github:bos/jj-stack/ec450cfe73101d1149dea37acd670bfdafc4ddea";

    vite-plus = {
      url = "github:ryoppippi/nix-vite-plus";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    home-manager.url = "github:nix-community/home-manager/release-26.11";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    fleet = {
      url = "git+https://tangled.org/did:plc:hgwwcgbf7wbgnplnbov473yu?ref=refs/tags/v1.1.0";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.home-manager.follows = "home-manager";
    };

    # Own terminal log viewer; pinned to a release tag so every host gets the
    # same binary without depending on the Homebrew tap.
    loggle = {
      url = "git+https://tangled.org/did:plc:vulohidzhivifsyvmp3qltbb?ref=refs/tags/v0.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Own Linear TUI that opens a Rex session per issue; pinned to a release tag.
    linrex = {
      url = "git+https://tangled.org/did:plc:sak5r5lb73ifchj3ivye42ob?ref=refs/tags/v0.4.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    food-tracker-src = {
      url = "git+ssh://git@github.com/maximilianpw/food-tracker?rev=0f2f2f594d8681b3348d6488b47bb5515cf864b4";
      flake = false;
    };

    # Its node_modules hash depends on the Bun version in its own lockfile.
    homelab-mcp = {
      url = "git+ssh://git@github.com/maximilianpw/homelab-mcp?ref=refs/tags/v0.1.1";
    };

    tangled = {
      url = "git+https://tangled.org/did:plc:j5hmlfdrwkvtxm7cjmu7j2is?ref=master&shallow=1";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.nixpkgs-go.follows = "nixpkgs-unstable";
    };

    # Own music server; consume its package rather than vendoring its source.
    leerr = {
      url = "git+https://tangled.org/did:plc:n6z2hrfiynsjhazdcx2nbkd2?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Prebuilt, proprietary Rex on its stable channel; the lock pins the
    # release's immutable URL. CI uses tests/stubs/rex so it is never built there.
    rex = {
      url = "https://pkgs.superlogical.com/rex/nix/stable.tar.gz";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Keep Rex Rune's nixpkgs and Zig pins to match its tested toolchain.
    rex-rune.url = "github:shuv1337/rex-rune/v0.23.1";

    # Anomaly's Hex dictation, built from source; replaces its self-updating
    # curl installer. Upstream tracks nixos-unstable. Home Manager is only used
    # by its checks.
    hex = {
      url = "github:anomalyco/hex";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.home-manager.follows = "home-manager";
    };

    # Herdr, the agent-aware terminal multiplexer, built from a release tag.
    # Upstream tracks nixos-unstable and pins its Rust toolchain through
    # rust-overlay.
    herdr = {
      url = "github:ogulcancelik/herdr/v0.9.5";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Own Herdr plugin for jj-first workspaces; config.toml binds its actions.
    # Bun >= 1.3.14 and JJ >= 0.46 need unstable.
    herdr-jj = {
      url = "git+https://tangled.org/did:plc:k6v63pn6bxnhpejkzr2ufgdg?ref=refs/tags/v0.1.1";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Own Herdr client for Rex servers; keeps Kim's and joyce's Herdr in step
    # with their Rex servers in both directions.
    herdr-rex = {
      url = "git+https://tangled.org/did:plc:vgmixouwlqnnmqfhxqobxul6?ref=main";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.herdr.follows = "herdr";
    };

    # Own Trade Republic tracker; consume its package and NixOS module.
    portfolio-tracker = {
      url = "github:maximilianpw/portfolio-tracker/v0.2.1";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Pi's configuration and extensions; linked from ~/pi-config where it is
    # cloned, and from this pin everywhere else.
    pi-config = {
      url = "git+https://tangled.org/did:plc:ctnoxyxfxpwyvqjbd6a6decz?ref=main";
      flake = false;
    };

    nix-darwin.url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    hyprland.url = "github:hyprwm/Hyprland";

    fenix = {
      url = "github:nix-community/fenix";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    nixos-wsl.url = "github:nix-community/NixOS-WSL";
    nixos-wsl.inputs.nixpkgs.follows = "nixpkgs";

    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";

    llm-agents.url = "github:numtide/llm-agents.nix";

    agent-tools = {
      url = "git+https://tangled.org/did:plc:dkpjkib6jrhou7ycsqwwbc6g?ref=main";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.llm-agents.follows = "llm-agents";
    };

    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.pre-commit.follows = "git-hooks";
    };

    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    git-hooks.url = "github:cachix/git-hooks.nix";
    git-hooks.inputs.nixpkgs.follows = "nixpkgs";

    nix-index-database.url = "github:nix-community/nix-index-database";
    nix-index-database.inputs.nixpkgs.follows = "nixpkgs";

    # Neovim configuration framework (users/maxpw/neovim). Its package set
    # follows nixpkgs-unstable, matching the editor Home Manager installs today.
    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    # Neovim development (0.13-dev) editor that `nvim` wraps. Its own
    # nixpkgs is kept: following ours can break its Tree-sitter vendor hashes.
    # The nested neovim-src revision is what `nix flake update` advances.
    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";

    # Manifest-based $HOME linker. Its nix-darwin module adds launch agents
    # even with no users.
    hjem = {
      url = "github:feel-co/hjem";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = inputs @ {
    self,
    git-hooks,
    nixpkgs,
    ...
  }: let
    inherit (nixpkgs) lib;
    hosts = import ./lib/inventory.nix {inherit lib;};

    overlays = import ./overlays.nix inputs;

    mkSystem = import ./lib/mksystem.nix {
      inherit overlays nixpkgs inputs;
      hostInventory = hosts;
    };

    nixosHosts = lib.filterAttrs (_: host: !host.darwin) hosts;
    darwinHosts = lib.filterAttrs (_: host: host.darwin) hosts;
    mkPkgs = system:
      import nixpkgs {
        inherit system overlays;
        config.allowUnfree = true;
      };

    # Nixvim editor package; language tooling comes from the same stable
    # package set Home Manager uses.
    nvim = system:
      import ./users/maxpw/neovim/packages.nix {
        inherit inputs system;
        toolPkgs = mkPkgs system;
      };

    tailnetApp = system: {
      type = "app";
      meta.description = "Import, plan and apply Tailscale policy and named services";
      program = lib.getExe (import ./infrastructure/tailscale {
        pkgs = nixpkgs.legacyPackages.${system};
        homelab = import ./homelab/inventory {inherit lib;};
      });
    };

    mkPreCommitCheck = system:
      git-hooks.lib.${system}.run {
        src = ./.;
        hooks = {
          actionlint.enable = true;
          # npins generates modules/agent-tools/npins/default.nix.
          alejandra = {
            enable = true;
            excludes = ["modules/agent-tools/npins/.*"];
          };
          statix.enable = true;
          statix.settings.ignore = ["machines/hardware" "modules/agent-tools/npins"];
          # bun2nix generates packages/workspaces/bun.nix.
          deadnix = {
            enable = true;
            excludes = ["machines/hardware/.*" "packages/workspaces/bun\\.nix"];
            settings.exclude = ["machines/hardware" "packages/workspaces/bun.nix"];
          };
        };
      };
  in {
    # Host outputs and fleet metadata derive from one typed, data-only source.
    lib.hosts = hosts;
    nixosConfigurations = lib.mapAttrs mkSystem nixosHosts;
    darwinConfigurations = lib.mapAttrs mkSystem darwinHosts;

    apps = {
      aarch64-darwin.tailnet = tailnetApp "aarch64-darwin";
      x86_64-linux = {
        tailnet = tailnetApp "x86_64-linux";

        # Locked reprovisioning tool. The layout itself remains intentionally
        # separate from live mounts and must only be run after a manual disk review.
        disko = {
          meta.description = "Manage disk layouts with Disko";
          type = "app";
          program = "${inputs.disko.packages.x86_64-linux.disko}/bin/disko";
        };
      };
    };

    # Eval-only checks catch typos, missing modules, and type errors without building.
    checks = import ./tests {
      inherit hosts inputs lib mkPreCommitCheck nixpkgs nvim self;
    };

    # Custom packages exposed as flake outputs so `nix build .#<name>` and
    # `nix-update --flake <name>` can find them. The overlay still injects
    # these into `pkgs.*` for module consumption — this is additive.
    packages = let
      editorPackages = system: {
        inherit (nvim system) nvim;
        inherit (mkPkgs system) lazygit-nvim-edit;
      };
    in {
      x86_64-linux = let
        pkgs = mkPkgs "x86_64-linux";
      in
        editorPackages "x86_64-linux"
        // {
          inherit (pkgs) cloudflared plannotator tailscale;
          inherit (pkgs) openmono openmono-nerd helium crypt-mail obsidian skills cliproxyapi cua-driver deadbolt hunkdiff nix-update pi-config pi-roam tunarr jellyfin jellyfin-web jellyfin-ffmpeg vite-plus t3code workspaces;
          inherit (inputs.jj-stack.packages.x86_64-linux) jj-stack;
        };
      aarch64-darwin = let
        pkgs = mkPkgs "aarch64-darwin";
      in
        editorPackages "aarch64-darwin"
        // {
          inherit (pkgs) cloudflared plannotator tailscale;
          inherit (pkgs) openmono openmono-nerd cua-driver deadbolt elyx skills hunkdiff nix-update obsidian pi-config vite-plus t3code workspaces;
          inherit (inputs.jj-stack.packages.aarch64-darwin) jj-stack;
        };
    };

    formatter = nixpkgs.lib.genAttrs ["aarch64-linux" "x86_64-linux" "aarch64-darwin"] (
      system: nixpkgs.legacyPackages.${system}.alejandra
    );

    devShells = nixpkgs.lib.genAttrs ["aarch64-linux" "x86_64-linux" "aarch64-darwin"] (system: let
      pkgs = nixpkgs.legacyPackages.${system};
    in {
      default = pkgs.mkShell {
        buildInputs = with pkgs;
          [
            actionlint
            age
            alejandra
            bashInteractive
            curl
            deadnix
            git
            gnumake
            gh
            jq
            nodejs
            python3
            rsync
            shellcheck
            sops
            statix
          ]
          # On macOS, use the host's Determinate Nix instead of shadowing it.
          ++ lib.optionals stdenv.hostPlatform.isLinux [nix];
        shellHook = ''
          # Child terminals need completion/readline support, not stdenv's minimal Bash.
          export SHELL=${pkgs.bashInteractive}/bin/bash
          ${self.checks.${system}.pre-commit-check.shellHook or ""}
          echo "Welcome to the Nix dev shell for ${system}"
        '';
      };
    });
  };
}
