{
  lib,
  sessionActions,
  quickshell,
}: let
  glyphs = {
    lock = "lock";
    logout = "logout";
    hibernate = "zzz";
    suspend = "moon";
    reboot = "refresh";
    shutdown = "power";
  };
in {
  shell = {
    setup_wizard_enabled = false;
    launch_apps_as_systemd_services = true;
    # Vicinae owns clipboard history. Don't retain a second copy.
    clipboard_enabled = false;
    panel = {
      open_near_click_control_center = !quickshell;
      control_center_placement =
        if quickshell
        then "floating"
        else "attached";
      control_center_position =
        if quickshell
        then "top_right"
        else "auto";
      session_placement = "floating";
      session_position = "center";
    };
    session.actions =
      map (item: {
        # With Noctalia's locker disabled its built-in lock row is hidden.
        action =
          if builtins.elem item.label ["lock" "hibernate"]
          then "command"
          else item.label;
        command = item.action;
        label = item.text;
        shortcut = item.keybind;
        glyph = glyphs.${item.label};
        countdown_seconds =
          if builtins.elem item.label ["logout" "reboot" "shutdown"]
          then 3
          else 0;
      })
      sessionActions;
  };

  # Hypridle and Hyprlock handle logind, lid close and suspend together.
  lockscreen.enabled = false;
  weather.enabled = false;
  brightness.minimum_brightness = 0.01;
  notification.follow_focused_output = true;
  osd = {
    follow_focused_output = true;
    position = "bottom_center";
    hide_delay_ms = 1000;
    kinds.lock_keys = false;
  };

  wallpaper = {
    default.path = "${../wallpapers}/futuristic-journey-simon-stalenhag.jpg";
    directory = "${../wallpapers}";
    transition = ["fade"];
  };
  theme = {
    mode = "dark";
    source = "wallpaper";
    wallpaper_scheme = "m3-tonal-spot";
    templates.user = lib.optionalAttrs quickshell {
      desktop_bar = {
        input_path = "${./bar-colors.template}";
        output_path = "$XDG_CACHE_HOME/noctalia/bar-colors.json";
      };
    };
  };

  bar.default =
    if quickshell
    then {enabled = false;}
    else {
      position = "top";
      thickness = 34;
      margin_ends = 6;
      margin_edge = 6;
      radius = 12;
      padding = 10;
      widget_spacing = 6;
      background_opacity = 0.96;
      start = ["workspaces" "active_window"];
      center = ["clock"];
      end = [
        "media"
        "recording"
        "privacy"
        "tray"
        "nightlight"
        "idle"
        "tailscale"
        "network"
        "bluetooth"
        "volume"
        "battery"
        "notifications"
        "control-center"
      ];
    };
  widget = lib.optionalAttrs (!quickshell) {
    workspaces = {
      active_pill_size = 1.8;
      pill_scale = 0.85;
      focused_output_only = true;
    };
    active_window.max_length = 240;
    clock = {
      format = "{:%a %d %b  ·  %H:%M}";
      actions.left = "panel-toggle control-center calendar";
    };
    media = {
      hide_when_no_media = true;
      max_length = 160;
      title_scroll = "on_hover";
    };
    privacy.hide_inactive = true;
    network.actions.right = "exec ${../waybar/scripts/network} menu";
    bluetooth.actions.right = "exec tui-popup bluetui";
    volume.actions.right = "exec tui-popup wiremix";
    battery.actions = {
      left = "panel-toggle control-center power";
      right = "exec desktop-toggle idle";
    };
    "control-center" = {
      glyph = "adjustments-horizontal";
      actions = {
        right = "panel-toggle session";
        middle = "exec desktop-toggle nightlight";
      };
    };
    idle.type = "maxpw/desktop:idle";
    nightlight.type = "maxpw/desktop:nightlight";
    tailscale.type = "maxpw/desktop:tailscale";
    recording.type = "maxpw/desktop:recording";
  };
  # Don't put a second idle inhibitor or night-light scheduler next to ours.
  control_center.shortcuts = map (type: {inherit type;}) ["wifi" "bluetooth" "mic_mute" "notification" "power_profile" "system"];
  plugins = {
    auto_update = "none";
    enabled = lib.optional (!quickshell) "maxpw/desktop";
    source = lib.optionals (!quickshell) [
      {
        name = "nix-config";
        kind = "path";
        location = "${./plugins}";
        enabled = true;
      }
    ];
  };
}
