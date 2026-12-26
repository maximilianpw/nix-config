# Colemak-DH everywhere: the console (LUKS prompt, tuigreet) is generated from
# the same XKB layout Hyprland uses (modules/desktop/linux/hyprland/hypr/conf/configuration.lua),
# so a password types the same at boot, login and the lock screen.
_: {
  console.useXkbConfig = true;
  services.xserver.xkb = {
    layout = "us";
    variant = "colemak_dh";
  };
}
