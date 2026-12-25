{
  # Public stand-in for the private homelab-mcp input, used only by CI through
  # `nix flake lock --override-input homelab-mcp path:./tests/stubs/homelab-mcp`.
  # CI has no SSH access to the repository. Mirror the options
  # homelab/media-mcp.nix sets from the real module when they change; the
  # service is inert.
  description = "CI stub for the private homelab-mcp flake";

  outputs = _: {
    nixosModules.default = {
      config,
      lib,
      pkgs,
      ...
    }: let
      cfg = config.services.homelab-mcp;
      inherit (lib) mkOption types;
    in {
      options.services.homelab-mcp = {
        enable = lib.mkEnableOption "the homelab-mcp CI stub";
        package = mkOption {
          type = types.package;
          default = (pkgs.writeShellScriptBin "homelab-mcp" "exit 1").overrideAttrs {version = "0.0.0-ci-stub";};
        };
        port = mkOption {type = types.port;};
        credentials = mkOption {
          type = types.attrsOf types.str;
          default = {};
        };
      };

      config = lib.mkIf cfg.enable {
        systemd.services.homelab-mcp = {
          description = "homelab-mcp (CI stub)";
          wantedBy = ["multi-user.target"];
          serviceConfig.ExecStart = lib.getExe cfg.package;
        };
      };
    };
  };
}
