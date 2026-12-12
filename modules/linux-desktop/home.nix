# Home Manager side of the Wayland desktop: GUI packages, session services,
# the terminal emulator and the cursor. Hyprland itself is
# modules/hyprland/home.nix.
{
  lib,
  osConfig,
  pkgs,
  ...
}: {
  home.packages = [
    pkgs.ghostty

    # Wayland desktop essentials
    pkgs.wl-clipboard
    pkgs.libnotify
    pkgs.adwaita-icon-theme

    # GUI applications
    pkgs.nautilus
    pkgs.loupe
    pkgs.papers
    pkgs.mpv
    pkgs.crypt-mail
    pkgs.discord
    pkgs.mongodb-compass
    pkgs.obsidian
    pkgs.opencode2-desktop
    pkgs.code-cursor
    pkgs.nextcloud-client
    pkgs.plex-desktop
    pkgs.yaak
    pkgs.t3code

    # System utilities
    pkgs.pavucontrol
    # Terminal panels for Bluetooth, Wi-Fi (NetworkManager) and PipeWire;
    # Hyprland opens them as floating windows through tui-popup.
    pkgs.bluetui
    pkgs.wifitui
    pkgs.wiremix
    pkgs.brightnessctl
    pkgs.playerctl
    pkgs.librespeed-cli
  ];

  dconf.settings."org/gnome/desktop/interface" = {
    color-scheme = "prefer-dark";
    icon-theme = "Adwaita";
  };

  xdg = {
    # Desktop-specific defaults leave ~/.config/mimeapps.list writable for
    # app registrations such as Claude's URL handler.
    configFile."hyprland-mimeapps.list".source = (pkgs.formats.ini {}).generate "hyprland-mimeapps.list" {
      "Default Applications" =
        {
          "inode/directory" = "org.gnome.Nautilus.desktop";
          "application/pdf" = "org.gnome.Papers.desktop";
          "text/plain" = "nvim.desktop";
          "x-scheme-handler/mailto" = "ly.anoma.inbox.desktop";
          "x-scheme-handler/inbox" = "ly.anoma.inbox.desktop";
          "x-scheme-handler/http" = "helium.desktop";
          "x-scheme-handler/https" = "helium.desktop";
        }
        // lib.genAttrs ["image/jpeg" "image/png" "image/webp" "image/gif" "image/avif" "image/svg+xml"] (_: "org.gnome.Loupe.desktop")
        // lib.genAttrs ["video/mp4" "video/webm" "video/x-matroska" "video/quicktime" "audio/mpeg" "audio/flac" "audio/ogg"] (_: "mpv.desktop");
    };

    # Linear ships no Linux app, so run the web app in its own Helium window.
    # Chromium names an --app window's class after its host and profile;
    # Hyprland's Hyper+L binding focuses it by that class.
    desktopEntries.linear = {
      name = "Linear";
      genericName = "Issue Tracker";
      exec = "${lib.getExe pkgs.helium} --app=https://linear.app";
      icon = "helium";
      categories = ["Office" "ProjectManagement"];
      settings.StartupWMClass = "chrome-linear.app__-Default";
    };

    # Run as a login shell so terminals load the session environment.
    configFile."ghostty/config".text =
      ''
        command = ${lib.getExe osConfig.custom.shells.login} -l
      ''
      + builtins.readFile ./ghostty.linux;
  };

  services.gnome-keyring = {
    enable = true;
    components = ["secrets"];
  };

  systemd.user.services.polkit-gnome = {
    Unit = {
      Description = "polkit-gnome Authentication Agent";
      After = ["graphical-session.target"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      ExecStart = "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
      Restart = "on-failure";
    };
    Install = {WantedBy = ["graphical-session.target"];};
  };

  # Proton Mail Bridge: local IMAP/SMTP gateway that himalaya talks to.
  # Runs headless once you've logged in interactively at least once
  # (`protonmail-bridge --cli` -> `login`). Bridge needs a Secret Service
  # keyring (e.g. gnome-keyring) to persist credentials; if login can't store
  # them, enable a keyring before relying on this unit.
  systemd.user.services.protonmail-bridge = {
    Unit = {
      Description = "Proton Mail Bridge";
      After = ["graphical-session.target" "gnome-keyring.service"];
      Wants = ["gnome-keyring.service"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      ExecStart = "${pkgs.protonmail-bridge}/bin/protonmail-bridge --noninteractive";
      Restart = "on-failure";
      RestartSec = 10;
    };
    Install = {WantedBy = ["graphical-session.target"];};
  };

  # Wayland scales logical cursor size by the monitor scale factor.
  home.pointerCursor = {
    name = "Vanilla-DMZ";
    package = pkgs.vanilla-dmz;
    size = 24;
    x11.enable = true;
  };
}
