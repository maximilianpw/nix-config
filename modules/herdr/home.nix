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
  herdr-jj = inputs.herdr-jj.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # config.toml's default shell and the Rex actions ported to Herdr custom
  # commands.
  script = name: deps: let
    mirrored = config.custom.herdr.rexWatch.enable && name != "herdr-shell";
  in
    pkgs.writeShellApplication {
      inherit name;
      # CI's proprietary Rex stand-in has no binary.
      runtimeInputs = deps ++ lib.optionals (mirrored && inputs.rex ? packages) [inputs.rex.packages.${pkgs.stdenv.hostPlatform.system}.default];
      text =
        lib.optionalString (name != "herdr-shell") ''
          export HERDR_REX_WATCH=${
            if mirrored
            then "1"
            else "0"
          }
        ''
        + lib.optionalString mirrored ''
          # Like herdr-rex watch --server local. Ignore any inherited remote.
          unset REX_SERVER REX_CLIENT REX_BLOCK REX_SESSION
          export HERDR_REX_SOCKET=${
            if pkgs.stdenv.hostPlatform.isDarwin
            then ''"$HOME/Library/Application Support/rex/server.sock"''
            else ''"$XDG_RUNTIME_DIR/rex/server.sock"''
          }
        ''
        + lib.optionalString (mirrored && name != "herdr-project-open") ''
          # A pane awaiting adoption has no stable destination. Never also type
          # a command into its shell while the watcher is attaching.
          identity=$(herdr pane get "''${HERDR_ACTIVE_PANE_ID:?}" | jq -er --arg socket "$HERDR_REX_SOCKET" '
            .result.pane.tokens | select(.rex_server == $socket)
            | [.rex_session, .rex_block] | select(all(.[]; type == "string" and length > 0)) | @tsv') || {
            echo "Wait for the local Rex pane to attach before launching work." >&2
            exit 1
          }
          IFS=$'\t' read -r HERDR_REX_SESSION HERDR_REX_BLOCK <<<"$identity"
          export HERDR_REX_SESSION HERDR_REX_BLOCK
        ''
        + ''
          exec ${lib.getExe pkgs.bash} ${./${name}.sh} "$@"
        '';
    };
in {
  options.custom.herdr = {
    rexWatch.enable = lib.mkEnableOption "keeping this host's default Herdr session and its Rex server in step both ways, for Herdr clients that add it as a machine";
  };

  config = lib.mkMerge [
    {
      home.packages = [
        herdr
        herdr-rex
        herdr-jj
        # fleet, fish and hostname come from the user and system profiles.
        (script "herdr-shell" [herdr pkgs.jq])
        (script "herdr-project-open" [herdr pkgs.coreutils pkgs.fzf pkgs.jq pkgs.zoxide])
        (script "herdr-run-split" [herdr pkgs.coreutils pkgs.jq])
        (script "herdr-agents-fanout" [herdr pkgs.coreutils pkgs.jq pkgs.workspaces])
      ];

      # Link the prebuilt release; never download or build at activation. The
      # plugin ID and its registry and state stay under Herdr's ownership.
      home.activation.linkHerdrJJ = lib.hm.dag.entryAfter ["writeBoundary"] ''
        run ${lib.getExe herdr} plugin link ${herdr-jj}/share/herdr-jj
      '';

      xdg.configFile = {
        # Herdr writes onboarding and Settings changes back to this file, so it
        # links to the checkout, not the store.
        "herdr/config.toml".source = homeFiles.mkRepoSource config.home.homeDirectory "users/maxpw/files/editable/.config/herdr/config.toml";
      };
    }

    (lib.mkIf (config.custom.herdr.rexWatch.enable && pkgs.stdenv.hostPlatform.isLinux) {
      systemd.user.services.herdr-rex-watch = {
        Unit.Description = "Mirror Rex sessions into Herdr";
        Service = {
          ExecStart = "${lib.getExe herdr-rex} watch --server local --adopt-new-workspaces";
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
          ProgramArguments = [(lib.getExe herdr-rex) "watch" "--server" "local" "--adopt-new-workspaces"];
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
