{
  config,
  lib,
  ...
}: let
  cfg = config.custom.opencode.server;
in {
  options.custom.opencode.server = {
    enable = lib.mkEnableOption "the OpenCode background server as a systemd user service";
    port = lib.mkOption {
      type = lib.types.port;
      description = "Loopback port the server listens on.";
    };
  };

  config = lib.mkIf cfg.enable {
    # `opencode serve --service` is the same background server the CLI starts on
    # demand; it registers itself in ~/.local/state/opencode/service.json, so
    # TUI launches attach to this one instead of spawning their own. The
    # `opencode` wrapper (modules/agents/cliproxyapi/home.nix) supplies the proxy key.
    # If the CLI stops the server (`opencode service set`, upgrades), it starts
    # a detached replacement; restart this unit to bring it back under systemd.
    systemd.user.services.opencode = {
      Unit = {
        Description = "OpenCode background server";
        After = ["network-online.target"];
      };

      Service = {
        ExecStart = "${config.home.homeDirectory}/.local/bin/opencode serve --service --hostname 127.0.0.1 --port ${toString cfg.port}";
        # Not `always`: a clean exit means another server already holds the
        # registration, and restarting would only loop against it.
        Restart = "on-failure";
        RestartSec = "5s";
        WorkingDirectory = "%h";
        Environment = [
          "PATH=${config.home.homeDirectory}/.local/bin:/etc/profiles/per-user/${config.home.username}/bin:/run/current-system/sw/bin"
        ];
      };

      Install.WantedBy = ["default.target"];
    };
  };
}
