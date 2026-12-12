{
  config,
  homeFiles,
  inputs,
  lib,
  pkgs,
  ...
}: let
  herdr = inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default;
  herdr-rex = inputs.herdr-rex.packages.${pkgs.stdenv.hostPlatform.system}.default;
  toml = pkgs.formats.toml {};

  # The Rex actions ported to Herdr custom commands; config.toml binds them.
  script = name: runtimeInputs:
    pkgs.writeShellApplication {
      inherit name runtimeInputs;
      text = ''
        exec ${lib.getExe pkgs.bash} ${./${name}.sh} "$@"
      '';
    };
in {
  options.custom.herdr = {
    rexSettings = lib.mkOption {
      inherit (toml) type;
      default = {};
      description = "herdr-rex's config.toml: named Rex servers and the default one.";
    };
    rexWatch.enable = lib.mkEnableOption "mirroring this host's Rex sessions into its default Herdr session, for Herdr clients that add it as a machine";
  };

  config = lib.mkMerge [
    {
      home.packages = [
        herdr
        herdr-rex
        (script "herdr-project-open" [herdr pkgs.coreutils pkgs.fzf pkgs.jq pkgs.zoxide])
        (script "herdr-run-split" [herdr pkgs.coreutils pkgs.jq])
        (script "herdr-agents-fanout" [herdr pkgs.coreutils pkgs.jq pkgs.workspaces])
      ];

      xdg.configFile = {
        # Herdr writes onboarding and Settings changes back to this file, so it
        # links to the checkout, not the store.
        "herdr/config.toml".source = homeFiles.mkRepoSource config.home.homeDirectory "users/maxpw/files/editable/.config/herdr/config.toml";
        "herdr-rex/config.toml" = lib.mkIf (config.custom.herdr.rexSettings != {}) {
          source = toml.generate "herdr-rex-config.toml" config.custom.herdr.rexSettings;
        };
      };
    }

    (lib.mkIf (config.custom.herdr.rexWatch.enable && pkgs.stdenv.hostPlatform.isLinux) {
      systemd.user.services.herdr-rex-watch = {
        Unit.Description = "Mirror Rex sessions into Herdr";
        Service = {
          ExecStart = "${lib.getExe herdr-rex} watch --server local";
          Environment = ["HERDR_BIN_PATH=${lib.getExe herdr}"];
          Restart = "always";
          RestartSec = "5s";
        };
        Install.WantedBy = ["default.target"];
      };
    })

    (lib.mkIf (config.custom.herdr.rexWatch.enable && pkgs.stdenv.hostPlatform.isDarwin) {
      launchd.agents.herdr-rex-watch = {
        enable = true;
        config = {
          ProgramArguments = [(lib.getExe herdr-rex) "watch" "--server" "local"];
          EnvironmentVariables.HERDR_BIN_PATH = lib.getExe herdr;
          RunAtLoad = true;
          KeepAlive = true;
          ThrottleInterval = 10;
          ProcessType = "Background";
          StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/herdr-rex-watch.log";
        };
      };
    })
  ];
}
