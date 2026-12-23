{
  config,
  homeFiles,
  hostRecord,
  lib,
  osConfig,
  pkgs,
  ...
}: let
  hyprConfigPath = "${config.home.homeDirectory}/nix-config/modules/hyprland/hypr";
  uwsmEnv = ''
    export GDK_BACKEND='wayland,x11,*'
    export QT_QPA_PLATFORM='wayland;xcb'
    export MOZ_ENABLE_WAYLAND=1
    export XCURSOR_THEME=Vanilla-DMZ
    export XCURSOR_SIZE=24
  '';

  inherit (osConfig.custom.hyprland) shell;
  quickshell = shell == "quickshell";
  sessionActions =
    builtins.filter (a: hostRecord.lockScreen || a.label != "lock")
    (builtins.fromJSON (builtins.readFile ./session-actions.json));
  desktop = pkgs.runCommand "quickshell-desktop" {} ''
    mkdir -p $out
    cp -R ${./quickshell}/. $out/
    ln -s ${./wallpapers} $out/wallpapers
    ln -s ${pkgs.writeText "session-actions.json" (builtins.toJSON sessionActions)} $out/session-actions.json
  '';
  nightlightTemperature = 3700;
  palette = builtins.readFile ./waybar/themes/mechabar.css;

  script = name: runtimeInputs:
    pkgs.writeShellApplication {
      inherit name runtimeInputs;
      text = ''
        export DESKTOP_SHELL=${shell}
        exec ${lib.getExe pkgs.bash} ${./${name}.sh} "$@"
      '';
    };

  hostLua =
    lib.optionalString hostRecord.lockScreen ''
      hl.bind("SUPER + ESCAPE", hl.dsp.exec_cmd("hyprlock"), { description = "Lock screen" })
    ''
    + ''
      return "${shell}"
    '';

  # Query system power, ignoring discharging Bluetooth peripherals.
  onBattery = "busctl get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower OnBattery";
  dpms = action: "hyprctl eval 'hl.dispatch(hl.dsp.dpms({ action = \"${action}\" }))'";
  screenOff = {
    timeout = 900;
    on-timeout = dpms "off";
    on-resume = dpms "on";
  };
in {
  home.packages =
    [
      pkgs.grim
      pkgs.slurp
      pkgs.hyprshutdown
      # nm-connection-editor, opened from the network menu.
      pkgs.networkmanagerapplet

      # Focus existing window or launch app (used by hyper key bindings)
      (pkgs.writeShellScriptBin "focus-or-launch" ''
        export FOCUS_OR_LAUNCH_JQ=${lib.escapeShellArg "${pkgs.jq}/bin/jq"}
        ${builtins.readFile ./focus-or-launch.sh}
      '')

      (script "screenshot" [
        pkgs.grim
        pkgs.slurp
        pkgs.hyprpicker
        pkgs.satty
        pkgs.jq
        pkgs.wl-clipboard
        pkgs.libnotify
      ])
      (script "keybinds-menu" [pkgs.jq])
      (script "screen-record" [pkgs.wf-recorder pkgs.slurp pkgs.libnotify pkgs.systemd])

      # Open a TUI in its own Ghostty window, or focus the one already open.
      # windowrules.lua floats the com.maxpw.tui.* classes.
      (pkgs.writeShellApplication {
        name = "tui-popup";
        text = ''
          app="''${1:?usage: tui-popup <command>}"
          class="com.maxpw.tui.$app"
          exec focus-or-launch "$class" ghostty --class="$class" -e "$app"
        '';
      })
      (pkgs.writeShellApplication {
        name = "desktop-toggle";
        runtimeInputs = [pkgs.libnotify pkgs.systemd];
        text = ''
          export DESKTOP_SHELL=${shell}
          export NIGHTLIGHT_TEMPERATURE=${toString nightlightTemperature}
          exec ${lib.getExe pkgs.bash} ${./desktop-toggle.sh} "$@"
        '';
      })
    ]
    ++ lib.optional (!quickshell) pkgs.wlogout
    ++ lib.optionals quickshell [
      pkgs.cava
      pkgs.procps
      (pkgs.writeShellScriptBin "desktop-network" (builtins.readFile ./waybar/scripts/network))
      (pkgs.writeShellScriptBin "desktop-tailscale" ''
        export DESKTOP_SHELL=quickshell
        ${builtins.readFile ./waybar/scripts/tailscale}
      '')
    ]
    ++ lib.optionals hostRecord.lockScreen [
      pkgs.hyprlock
    ];

  programs = {
    quickshell = lib.mkIf quickshell {
      enable = true;
      configs = {inherit desktop;};
      activeConfig = "desktop";
      systemd.enable = true;
    };
    waybar = lib.mkIf (!quickshell) {
      enable = true;
      # 0.16 detects the Lua dispatcher used by Hyprland 0.57. Stable's
      # workspace buttons still send the legacy dispatch protocol.
      package = pkgs.unstable.waybar;
      systemd.enable = true;
    };
  };

  systemd.user.services = lib.mkMerge [
    (lib.mkIf quickshell {
      quickshell.Unit = {
        PartOf = [config.wayland.systemd.target];
        X-Restart-Triggers = ["${desktop}"];
      };
    })
    (lib.mkIf (!quickshell) {
      waybar.Unit.X-Reload-Triggers = ["${./waybar}"];
    })
    (lib.mkIf osConfig.services.upower.enable {
      panel-mode-for-power = {
        Unit = {
          Description = "Reapply the internal panel mode when the power source changes";
          After = [config.wayland.systemd.target];
          PartOf = [config.wayland.systemd.target];
        };
        Service = {
          ExecStart = lib.getExe (pkgs.writeShellApplication {
            name = "panel-mode-for-power";
            runtimeInputs = [pkgs.glib osConfig.programs.hyprland.package];
            text = ''
              gdbus monitor --system --dest org.freedesktop.UPower --object-path /org/freedesktop/UPower |
                while read -r line; do
                  case $line in
                  *OnBattery*) hyprctl eval 'package.loaded["conf.monitors"].apply_internal()' ;;
                  esac
                done
            '';
          });
          Restart = "on-failure";
        };
        Install.WantedBy = [config.wayland.systemd.target];
      };
    })
  ];

  services = {
    hyprpaper.enable = !quickshell;

    swaync = lib.mkIf (!quickshell) {
      enable = true;
      settings = builtins.fromJSON (builtins.readFile ./swaync/config.json);
      style = palette + builtins.readFile ./swaync/style.css;
    };

    swayosd.enable = !quickshell;

    # Fixed times rather than gammastep's solar elevation; SUPER + SHIFT + N
    # overrides until the next profile change.
    hyprsunset = {
      enable = true;
      settings.profile = [
        {
          time = "7:00";
          identity = true;
        }
        {
          time = "20:00";
          temperature = nightlightTemperature;
        }
      ];
    };

    hypridle = {
      enable = true;
      settings =
        if hostRecord.lockScreen
        then {
          # Lock before any suspend (lid close included), not only on idle.
          general = {
            lock_cmd = "pidof hyprlock || hyprlock";
            before_sleep_cmd = "loginctl lock-session";
            after_sleep_cmd = dpms "on";
            inhibit_sleep = 3;
          };
          listener =
            [
              {
                timeout = 600;
                # Only skip locking when UPower confirms external power.
                on-timeout =
                  if osConfig.services.upower.enable
                  then ''test "$(${onBattery})" = "b false" || loginctl lock-session''
                  else "loginctl lock-session";
              }
              screenOff
            ]
            ++ lib.optional osConfig.services.upower.enable {
              timeout = 3600;
              on-timeout = ''test "$(${onBattery})" = "b true" && systemctl suspend-then-hibernate'';
            };
        }
        else {listener = [screenOff];};
    };
  };

  xdg.configFile =
    lib.optionalAttrs (!quickshell) {
      "waybar".source = ./waybar;
      "waybar".recursive = true;
      "wlogout/layout".text = lib.concatMapStringsSep "\n" builtins.toJSON sessionActions;
      "wlogout/colors.css".text = palette + builtins.readFile ./wlogout/colors.css;
      "wlogout/style.css".text =
        builtins.replaceStrings
        ["@WLOGOUT_ICONS@"]
        ["${pkgs.wlogout}/share/wlogout/icons"]
        (builtins.readFile ./wlogout/style.css);
    }
    // (homeFiles.symlinkDir {
      dir = ./hypr;
      outOfStoreDir = hyprConfigPath;
      prefix = "hypr";
    })
    // {
      "uwsm/env".text = uwsmEnv;
      "hypr/host.lua".text = hostLua;
      "hypr/lock.jpg" = lib.mkIf hostRecord.lockScreen {
        source = ./wallpapers/futuristic-journey-simon-stalenhag.jpg;
      };
    };
}
