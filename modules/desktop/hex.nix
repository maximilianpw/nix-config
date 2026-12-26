{inputs, ...}: {
  imports = [inputs.hex.homeManagerModules.default];

  programs.hex = {
    enable = true;
    autostart = true;
    shortcut = "option+space";
    # Hyprland hands portal shortcuts no key, so the recorded shortcut never
    # fires; xx-hotkey-v1 (Hyprland 0.57+) lets Hex bind it itself.
    settings."labs.compositor_shortcuts" = true;
  };
}
