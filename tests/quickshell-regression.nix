{
  home,
  pkgs,
}: let
  inherit (home.programs) quickshell;
  probe = pkgs.writeShellScript "desktop-probe" "echo '{}'";
  agenda = pkgs.writeShellScriptBin "desktop-agenda" "echo '[]'";
in
  assert quickshell.enable && quickshell.activeConfig == "desktop";
  assert !home.services.swaync.enable && !home.services.hyprpaper.enable && !home.services.swayosd.enable;
    pkgs.runCommand "quickshell-regression" {
      nativeBuildInputs = [quickshell.package pkgs.sway pkgs.dbus pkgs.libnotify pkgs.brightnessctl agenda];
    } ''
      export HOME=$PWD/home XDG_RUNTIME_DIR=$PWD/run LANG=C.UTF-8
      mkdir -pm700 "$HOME/.config/quickshell" "$XDG_RUNTIME_DIR" bin
      ln -s ${quickshell.configs.desktop} "$HOME/.config/quickshell/desktop"
      for name in screen-record desktop-toggle desktop-tailscale; do
        ln -s ${probe} bin/$name
      done
      export PATH=$PWD/bin:$PATH
      export WLR_BACKENDS=headless WLR_RENDERER=pixman QT_QPA_PLATFORM=wayland QT_QUICK_BACKEND=software
      timeout 30 dbus-run-session --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- bash ${./quickshell-regression.sh}
      touch "$out"
    ''
