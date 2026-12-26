{
  config,
  isDarwin,
  lib,
  pkgs,
  ...
}: let
  cfg = config.custom.deadbolt;
  inherit (pkgs) deadbolt;
  extensionDir = "${config.xdg.dataHome}/deadbolt/extension";

  # What `deadbolt browser install` would write, pointed at this generation's
  # binary instead of whichever one last ran the command.
  nativeHost = builtins.toJSON {
    name = "anomaly.deadbolt.browser";
    description = "Deadbolt password manager";
    path = lib.getExe deadbolt;
    type = "stdio";
    allowed_origins = ["chrome-extension://jhocodkhpifjndffenppfmdkmiolngal/"];
  };
  nativeHostFile = "net.imput.helium/NativeMessagingHosts/anomaly.deadbolt.browser.json";
in {
  options.custom.deadbolt.desktop.enable = lib.mkEnableOption "Deadbolt's Helium extension, its native messaging host, and (on Linux) a launcher entry";

  config = lib.mkMerge [
    {home.packages = [deadbolt];}

    (lib.mkIf cfg.desktop.enable {
      home.file = lib.optionalAttrs isDarwin {
        "Library/Application Support/${nativeHostFile}".text = nativeHost;
      };
      xdg.configFile = lib.optionalAttrs (!isDarwin) {
        ${nativeHostFile}.text = nativeHost;
      };

      # The app's first opening writes its own entry here, pointing at the
      # store path it ran from, unless a file already exists at this path.
      xdg.dataFile = lib.optionalAttrs (!isDarwin) {
        "applications/anomaly.deadbolt.desktop".text = ''
          [Desktop Entry]
          Type=Application
          Name=Deadbolt
          GenericName=Password Manager
          Exec=${lib.getExe deadbolt} app
          Terminal=false
          Categories=Utility;Security;
          StartupNotify=true
          StartupWMClass=anomaly.deadbolt
        '';
      };

      # Chromium records an unpacked extension by its resolved path, so a store
      # symlink would pin one generation; keep a real copy current instead.
      # Load it once from chrome://extensions (Developer mode, Load unpacked),
      # then click reload there after a deadbolt update.
      home.activation.deadboltExtension = lib.hm.dag.entryAfter ["writeBoundary"] ''
        src=${deadbolt.extension}
        dest=${lib.escapeShellArg extensionDir}
        if ! ${pkgs.diffutils}/bin/cmp -s "$src/manifest.json" "$dest/manifest.json"; then
          run mkdir -p "$(dirname "$dest")"
          run rm -rf "$dest.new"
          run cp -R "$src" "$dest.new"
          run chmod -R u+w "$dest.new"
          run rm -rf "$dest"
          run mv "$dest.new" "$dest"
          verboseEcho "Deadbolt extension $(${lib.getExe pkgs.jq} -r .version "$src/manifest.json") is in $dest; reload it in chrome://extensions"
        fi
      '';
    })
  ];
}
