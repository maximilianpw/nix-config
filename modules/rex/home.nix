{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: {
  imports = [inputs.rex.homeManagerModules.default];

  programs.rex.enable = true;
  # Rex.app owns the server on macOS. On Linux the login server, when
  # configured, reuses this personal server through its local socket.
  services.rex.enable = pkgs.stdenv.hostPlatform.isLinux;

  # The JJ/Git workspace picker behind the workspace_* and agents_fanout
  # actions in ~/.config/rex/projects.lua.
  home.packages = [pkgs.workspaces];

  # Rex delivers events only to a running `rex do` script, never to init.lua,
  # so labelling panes as they change directory needs this process. The app
  # owns the server: with autostart the CLI would start its own, older or
  # newer than the app expects, whenever this ran first at login.
  launchd.agents.rex-pane-labels = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    config = {
      ProgramArguments = [
        "${config.home.profileDirectory}/bin/rex"
        "--autostart=false"
        "do"
        "${./pane-labels.lua}"
        "--all"
        "git=${lib.getExe config.programs.git.package}"
        "jj=${lib.getExe config.programs.jujutsu.package}"
      ];
      RunAtLoad = true;
      # The script exits when the server is away or restarts; retry until it is back.
      KeepAlive = true;
      ThrottleInterval = 30;
      ProcessType = "Background";
    };
  };
}
