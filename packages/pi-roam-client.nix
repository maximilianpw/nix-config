{
  lib,
  stdenv,
  openssh,
  makeDesktopItem,
  symlinkJoin,
  writeShellApplication,
  target,
}: let
  url = "http://127.0.0.1:8799/";
  client = writeShellApplication {
    name = "pi-roam-client";
    runtimeInputs = [openssh];
    text = ''
      # Use Fleet's pinned SSH host over Tailscale. A separate control socket
      # keeps the forward independent of unrelated interactive SSH sessions.
      ssh -S "$HOME/.ssh/pi-roam-%C" -o ControlMaster=auto -o ControlPersist=10m \
        -o ExitOnForwardFailure=yes -o ConnectTimeout=10 -o ForwardAgent=no \
        -L 127.0.0.1:8799:127.0.0.1:8799 ${lib.escapeShellArg "fleet-forward-${target}"} true

      if [[ "''${1:-}" == --print-url ]]; then
        echo ${lib.escapeShellArg url}
        exit 0
      fi
      ${
        if stdenv.hostPlatform.isDarwin
        then "exec /usr/bin/open ${url}"
        else "exec helium --app=${url}"
      }
    '';
  };
  desktop = makeDesktopItem {
    name = "pi-roam";
    desktopName = "Pi Roam";
    comment = "Connect to Pi Roam on ${target} over Tailscale";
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
