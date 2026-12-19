let
  fontFamily = "Maple Mono NF";
  fontSize = 14.5;
  lightTheme = "merino-light";
  paneDensity = "compact";
in {
  inherit fontFamily fontSize lightTheme paneDensity;

  rune = {
    font_family = fontFamily;
    font_size = fontSize;
    font_size_unit = "pt";
    terminal.font = {
      style = "regular";
      weight = 500; # Medium
    };
    match_system_appearance = true;
    light_chrome_theme = lightTheme;
    dark_chrome_theme = "catppuccin_mocha";
    terminal_theme = "follow_chrome";
    terminal_theme_chosen = true;
    sidebar_open = true;
    vertical_tabs = true;
    tabs_by_state = false;
    pane_density = paneDensity;
    interface = {
      tab_icon_color = "never";
      background_opacity = 1.0;
      fade_inactive_panes = true;
      fade_inactive_pane_headers = true;
      fade_pane_headers_in_inactive_window = true;
    };
    notifications = {
      show_in_tabs = false;
      system_notifications = true;
    };
  };
}
