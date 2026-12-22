{
  lib,
  stdenv,
  makeDesktopItem,
  symlinkJoin,
  writeShellApplication,
  url,
}: let
  address = lib.escapeShellArg url;
  client = writeShellApplication {
    name = "pi-roam-client";
    text = ''
      if [[ "''${1:-}" == --print-url ]]; then
        echo ${address}
        exit 0
      fi
      ${
        if stdenv.hostPlatform.isDarwin
        then "exec /usr/bin/open ${address}"
        else "exec helium --app=${address}"
      }
    '';
  };
  desktop = makeDesktopItem {
    name = "pi-roam";
    desktopName = "Pi Roam";
    comment = "Open Pi Roam over Tailscale";
    exec = lib.getExe client;
    icon = "helium";
    categories = ["Development"];
  };
in
  if stdenv.hostPlatform.isDarwin
  then client
  else
    symlinkJoin {
      name = "pi-roam-client";
      paths = [client desktop];
      meta.mainProgram = "pi-roam-client";
    }
