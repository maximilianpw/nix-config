{
  home,
  pkgs,
}: let
  inherit (home.programs) quickshell;
  probe = pkgs.writeShellScript "desktop-probe" "echo '{}'";
in
  assert quickshell.enable && quickshell.activeConfig == "desktop";
  assert !home.services.swaync.enable && !home.services.hyprpaper.enable && !home.services.swayosd.enable;
    pkgs.runCommand "quickshell-regression" {
      nativeBuildInputs = [quickshell.package pkgs.sway pkgs.dbus pkgs.libnotify pkgs.brightnessctl pkgs.procps];
    } ''
      export HOME=$PWD/home XDG_RUNTIME_DIR=$PWD/run LANG=C.UTF-8
      mkdir -pm700 "$HOME/.config/quickshell" "$XDG_RUNTIME_DIR" bin
      ln -s ${quickshell.configs.desktop} "$HOME/.config/quickshell/desktop"
      cp ${./quickshell-interactions.qml} "$HOME/.config/quickshell/interactions.qml"
      for name in screen-record desktop-toggle desktop-tailscale; do
        ln -s ${probe} bin/$name
      done
      ln -s ${pkgs.writeShellScript "keybinds-menu" ''
        test "$1" = --list || exit 1
        echo 'SUPER + P  —  Screenshot region'
        echo 'SUPER + 1  —  Workspace 1'
        touch shortcuts-listed
      ''} bin/keybinds-menu
      ln -s ${pkgs.writeShellScript "fleet" ''
        case "$*" in
          'list --json') echo '{"hosts":[{"name":"laptop","current":true},{"name":"lab"}]}' ;;
          'agents --local --json') echo '[{"agent":"pi","state":"needs-input","cwd":"/tmp/test","session_id":"session:test"},{"agent":"runner","state":"running"}]' ;;
          'pick --all --where online') echo laptop ;;
          *) exit 1 ;;
        esac
        touch "fleet-$1"
      ''} bin/fleet
      ln -s ${pkgs.writeShellScript "rex" ''
        test "$*" = '--autostart=false ls --json' || exit 1
        echo '{"sessions":[{"label":"test","session_id":"session:test"}]}'
        touch sessions-listed
      ''} bin/rex
      export PATH=$PWD/bin:$PATH
      export WLR_BACKENDS=headless WLR_RENDERER=pixman QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
      timeout 30 dbus-run-session --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- bash ${./quickshell-regression.sh}
      touch "$out"
    ''
