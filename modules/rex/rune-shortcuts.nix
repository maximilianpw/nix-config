# Keep Super for Hyprland. Command becomes Alt, and Option+Command
# becomes Ctrl+Alt. Rune already binds Ctrl+Alt+arrows to focus panes.
let
  bind = keys: action: {inherit keys action;};
  send = keys: key: bind keys "pane.send_key" // {args = {inherit key;};};
  tab = digit:
    bind "alt+[Digit${toString digit}]" "client.tab.goto"
    // {
      args.index =
        if digit == 9
        then -1
        else digit;
    };
  # Remove conflicting defaults rather than leaving a second action that
  # can fire when the first is unavailable (e.g. at the last tab).
  replace = keys: action: [(bind keys null) (bind keys action)];
in {
  # shortcuts.json can only clear the whole chord, including Rex's Lua
  # navigation. Rune's recorded layer can remove just the Linux default.
  recorded_shortcuts = [
    {
      keys = ["ctrl+k"];
      action = "session.switch";
      remove = true;
    }
  ];

  shortcuts =
    [
      (bind "ctrl+alt+f" "client.full_screen.toggle")
      (bind "alt+w" "client.close")
      (bind "alt+shift+p" "client.palette.toggle")
      (bind "alt+," "client.settings")
      (bind "alt+n" "session.new")
      (bind "alt+k" "session.switch")
      (bind "alt+r" "session.refresh")
      (bind "alt+shift+t" "client.undo_close")
      (bind "alt+t" "client.tab.new")
      (bind "ctrl+alt+w" "client.tab.close")
      (bind "alt+shift+]" "client.tab.next")
      (bind "alt+shift+[" "client.tab.previous")
      (bind "ctrl+alt+[" "client.history.back")
      (bind "ctrl+alt+]" "client.history.forward")
    ]
    ++ replace "ctrl+tab" "client.tab.next"
    ++ replace "ctrl+shift+tab" "client.tab.previous"
    ++ replace "ctrl+shift+up" "client.tab.move.backward"
    ++ replace "ctrl+shift+down" "client.tab.move.forward"
    ++ builtins.genList (n: tab (n + 1)) 9
    ++ builtins.concatMap (direction: [
      (bind "alt+shift+${direction}" "pane.split.${direction}")
      (bind "ctrl+alt+shift+${direction}" "pane.move.${direction}")
    ]) ["left" "right" "up" "down"]
    # Rune defaults to split down and toggle toolbar on these chords.
    ++ replace "ctrl+alt+d" "lazydocker_float"
    ++ replace "ctrl+alt+shift+t" "client.pane_headers.toggle"
    # Rune recognizes the shared Cmd+B action but cannot run it.
    ++ replace "cmd+b" "move_pane_to_new_tab"
    ++ [
      # Alt equivalents for init.lua. Ctrl+H/J/K/L, Ctrl+Space and the
      # resize mode itself already come from the shared Rex server.
      (bind "alt+g" "lazygit_float")
      (bind "alt+o" "project_open")
      (bind "alt+e" "run_split")
      (bind "alt+j" "workspace_open")
      (bind "alt+u" "agents_fanout")
      (bind "alt+b" "move_pane_to_new_tab")
      (bind "alt+i" "kim_session")
      (bind "ctrl+alt+r" "client.mode.enter" // {args.name = "resize";})

      (bind "alt+d" "pane.split.right")
      (bind "alt+shift+d" "pane.split.down")
      (bind "alt+enter" "pane.split.auto")
      (bind "alt+]" "pane.focus_next")
      (bind "alt+[" "pane.focus_previous")
      (bind "ctrl+alt+enter" "pane.float")
      (bind "ctrl+alt+m" "pane.minimize_layer")
      (bind "ctrl+alt+shift+enter" "minimize_floating_panes")
      (bind "alt+shift+enter" "pane.zoom")
      (bind "alt+p" "client.palette.toggle")
      (bind "ctrl+alt+i" "pane.insert_path")
      (bind "alt+a" "pane.select_all")
      (bind "alt+c" "pane.copy")
      (bind "alt+v" "pane.paste")
      (bind "alt+shift+c" "pane.copy_mode")
      (send "alt+backspace" "ctrl+u")
      (send "alt+left" "ctrl+a")
      (send "alt+right" "ctrl+e")
      (bind "alt+up" "client.prompt.previous")
      (bind "alt+down" "client.prompt.next")
      (bind "alt+pageup" "client.scroll.page_up")
      (bind "alt+pagedown" "client.scroll.page_down")
      # Rune clamps line deltas to the beginning and end of scrollback.
      (bind "alt+home" "pane.scroll" // {args.lines = -2147483647;})
      (bind "alt+end" "pane.scroll" // {args.lines = 2147483647;})
      (bind "alt+f" "client.find.open")
      # Outside Find, Alt+G still opens Lazygit and Shift+Alt+G opens a directory.
      (bind "alt+g" "client.find.next" // {args.when = "searching";})
      (bind "alt+shift+g" "pane.go_to_directory")
      (bind "alt+shift+g" "client.find.previous" // {args.when = "searching";})
      (bind "alt+shift+=" "client.font.increase")
      (bind "alt+=" "client.font.increase")
      (bind "alt+-" "client.font.decrease")
      (bind "alt+[Digit0]" "client.font.reset")
      (bind "alt+/" "client.sidebar.toggle")
      (bind "alt+." "client.activity")
      (bind "ctrl+alt+t" "client.toolbar.toggle")
    ];
}
