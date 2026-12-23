{
  hosts,
  inputs,
  lib,
  mkPreCommitCheck,
  nixpkgs,
  nvim,
  self,
}: {
  x86_64-linux = {
    amp-orb-provider-regression = import ./amp-orb-provider-regression.nix {
      inherit lib nixpkgs;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      package = self.nixosConfigurations.kim.pkgs.amp-cli;
      kim = self.nixosConfigurations.kim.config;
      cuno = self.nixosConfigurations.cuno.config;
    };
    opencode-config-regression = import ./opencode-config-regression.nix {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      package = self.nixosConfigurations.kim.pkgs.opencode2;
      plannotatorVersion = self.nixosConfigurations.kim.pkgs.plannotator.version;
      home = self.nixosConfigurations.kim.config.home-manager.users.maxpw;
    };
    git-merge-regression = import ./git-merge-regression.nix {
      inherit lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      home = self.nixosConfigurations.kim.config.home-manager.users.maxpw;
    };
    jujutsu-workflow-regression = import ./jujutsu-workflow-regression.nix {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      home = self.nixosConfigurations.kim.config.home-manager.users.maxpw;
      stackPackage = self.packages.x86_64-linux.jj-stack;
    };
    workspaces-regression = import ./workspaces-regression.nix {
      inherit lib;
      inherit (self.nixosConfigurations.kim) pkgs;
      package = self.packages.x86_64-linux.workspaces;
    };
    opencode-quota-regression = import ./opencode-quota-regression.nix {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    };
    starship-prompt-regression = import ./starship-prompt-regression.nix {
      inherit lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      home = self.nixosConfigurations.kim.config.home-manager.users.maxpw;
    };
    # Upstream runs tests in the package build and memory-heavy lint separately.
    leerr-package = inputs.leerr.packages.x86_64-linux.default;
    leerr-lint = inputs.leerr.checks.x86_64-linux.lint;
    t3code-package = import ./t3code-package-check.nix {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      package = self.packages.x86_64-linux.t3code;
    };
    eval-kim = self.nixosConfigurations.kim.config.system.build.toplevel;
    eval-harry = self.nixosConfigurations.harry.config.system.build.toplevel;
    laptop-regression = import ./laptop-regression.nix {
      inherit lib;
      inherit (self.nixosConfigurations.harry) config pkgs;
    };
    quickshell-regression = import ./quickshell-regression.nix {
      inherit (self.nixosConfigurations.harry) pkgs;
      home = self.nixosConfigurations.harry.config.home-manager.users.maxpw;
    };
    eval-cuno = self.nixosConfigurations.cuno.config.system.build.toplevel;
    nvim = (nvim "x86_64-linux").nvim-check;
    hjem-lifecycle-regression = import ./hjem-lifecycle-regression.nix {
      inherit (inputs) hjem;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    };
    pre-commit-check = mkPreCommitCheck "x86_64-linux";
    homelab-invariants-regression = import ./homelab-invariants-regression.nix {
      config = self.nixosConfigurations.kim.config;
      inherit lib;
      pkgs = self.nixosConfigurations.kim.pkgs;
    };
    homelab-inventory-regression = import ./homelab-inventory-regression.nix {
      config = self.nixosConfigurations.kim.config;
      inherit lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    };
    tailscale-serve-regression = import ./tailscale-serve-regression.nix {
      inherit lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    };
    homelab-backup-regression = import ./homelab-backup-regression.nix {
      config = self.nixosConfigurations.kim.config;
      inherit lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    };
    template-regression = import ./template-regression.nix {
      inherit lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    };
    monitoring-regression = import ./monitoring-regression.nix {
      inherit (self.nixosConfigurations.kim) config extendModules;
      inherit lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
    };
    fleet-installed-regression = import ./fleet-installed-regression.nix {
      inherit lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      fleetPackages = inputs.fleet.packages;
      harry = self.nixosConfigurations.harry.config.home-manager.users.maxpw;
      cuno = self.nixosConfigurations.cuno.config.home-manager.users.maxpw;
      kim = self.nixosConfigurations.kim.config.home-manager.users.maxpw;
      joyce = self.darwinConfigurations.joyce.config.home-manager.users.max-vev;
    };
    fleet-trust-regression = import ./fleet-trust-regression.nix {
      inherit hosts lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      configs =
        lib.mapAttrsToList (name: host: {
          config =
            if host.darwin
            then self.darwinConfigurations.${name}.config
            else self.nixosConfigurations.${name}.config;
          inherit (host) user;
          isDarwin = host.darwin;
        })
        hosts;
    };
  };
  aarch64-darwin = {
    opencode-config-regression = import ./opencode-config-regression.nix {
      pkgs = nixpkgs.legacyPackages.aarch64-darwin;
      package = self.darwinConfigurations.joyce.pkgs.opencode2;
      plannotatorVersion = self.darwinConfigurations.joyce.pkgs.plannotator.version;
      home = self.darwinConfigurations.joyce.config.home-manager.users.max-vev;
    };
    git-merge-regression = import ./git-merge-regression.nix {
      inherit lib;
      pkgs = nixpkgs.legacyPackages.aarch64-darwin;
      home = self.darwinConfigurations.joyce.config.home-manager.users.max-vev;
    };
    jujutsu-workflow-regression = import ./jujutsu-workflow-regression.nix {
      pkgs = nixpkgs.legacyPackages.aarch64-darwin;
      home = self.darwinConfigurations.joyce.config.home-manager.users.max-vev;
      stackPackage = self.packages.aarch64-darwin.jj-stack;
    };
    t3code-package = import ./t3code-package-check.nix {
      pkgs = nixpkgs.legacyPackages.aarch64-darwin;
      package = self.packages.aarch64-darwin.t3code;
    };
    eval-joyce = self.darwinConfigurations.joyce.system;
    nvim = (nvim "aarch64-darwin").nvim-check;
    hjem-lifecycle-regression = import ./hjem-lifecycle-regression.nix {
      inherit (inputs) hjem;
      pkgs = nixpkgs.legacyPackages.aarch64-darwin;
    };
    pre-commit-check = mkPreCommitCheck "aarch64-darwin";
  };
}
