{
  config,
  inputs,
  isLinuxDesktop,
  lib,
  osConfig,
  pkgs,
  ...
}: let
  runeShortcuts = import ./rune-shortcuts.nix;
  runeAppearance = pkgs.writeText "rex-rune-appearance.json" (builtins.toJSON (
    (import ./appearance.nix).rune // {inherit (runeShortcuts) recorded_shortcuts;}
  ));
  applyAppearance = pkgs.writeShellApplication {
    name = "rex-rune-appearance";
    runtimeInputs = [pkgs.coreutils pkgs.jq pkgs.util-linux];
    text = builtins.readFile ./rune-appearance.sh;
  };
in {
  imports = [
    inputs.rex.homeManagerModules.default
    inputs.rex-blood.homeModules.default
  ];

  programs.rex.enable = true;
  # Stands in until Rex has a client for Linux. Keys and actions come from Rex's
  # init.lua. The host is here because Rex ignores one with remote_control, which
  # lets everyone who can use Kim's Rex server run actions in this window.
  programs.rex-blood = {
    enable = isLinuxDesktop;
    settings.hosts = [
      {
        name = "kim";
        address = "http://kim.liger-shilling.ts.net:7297";
        remote_control = true;
      }
    ];
  };
  # Rex.app owns the server on macOS. On Linux the login server, when
  # configured, reuses this personal server through its local socket.
  services.rex = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    enable = true;
    # Hosts without a login server join the tailnet as their own node; the first
    # start needs a sign-in (`rex server status` shows the link). Rex keys the
    # saved identity by this name, so renaming a host enrolls it again.
    tailscale = {
      enable = !osConfig.services.rex.loginServer.enable;
      hostname = "${osConfig.networking.hostName}-rex";
    };
  };

  xdg.configFile."rex-rune/shortcuts.json" = lib.mkIf isLinuxDesktop {
    text = builtins.toJSON {inherit (runeShortcuts) shortcuts;};
  };

  # Rune stores hosts and session history in the same writable file as its UI.
  home.activation.rexRuneAppearance = lib.mkIf isLinuxDesktop (lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${lib.getExe applyAppearance} ${lib.escapeShellArg "${config.xdg.configHome}/rex-rune/workspace.json"} ${runeAppearance}
  '');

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
