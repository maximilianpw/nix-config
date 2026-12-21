{
  pkgs,
  homelab,
}: let
  jsonc = pkgs.fetchzip {
    url = "https://registry.npmjs.org/jsonc-parser/-/jsonc-parser-3.3.1.tgz";
    hash = "sha256-eZb4Epz0UsTTaSstqBl46Sy/KRyKaJ+vBUJ92/6wsZY=";
  };
in
  pkgs.writeShellApplication {
    name = "tailnet";
    runtimeInputs = [pkgs.nodejs pkgs.opentofu pkgs.sops];
    runtimeEnv = {
      JSONC_PARSER = "${jsonc}/lib/umd/main.js";
      TAILNET_INVENTORY = pkgs.writeText "tailnet-services.json" (builtins.toJSON homelab.tailnetServices);
    };
    text = ''
      if [[ "''${1:-}" == test ]]; then
        export PATH="${pkgs.age}/bin:$PATH"
        exec ${pkgs.python3}/bin/python3 infrastructure/tailscale/tailnet-test.py ${./tailnet.mjs}
      fi
      exec node ${./tailnet.mjs} "$@"
    '';
  }
