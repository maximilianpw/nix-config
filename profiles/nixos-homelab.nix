# Headless NixOS server (kim): homelab services come from machines/kim.nix;
# this adds the local CLIProxyAPI server, unattended agent work and host-key
# sops decryption.
{
  homelab,
  hostRecord,
  ...
}: {
  imports = [./nixos-native.nix];

  custom.cliproxyapi.server.enable = true;

  home-manager.sharedModules = [
    ../homelab/morning-report/home.nix
    {
      custom = {
        cliproxyapi.endpoint = "local";
        morningReport.enable = hostRecord.longRunningAgents;
        opencode.server = {
          enable = true;
          inherit (homelab.services.opencode.endpoint) port;
        };
        t3code.server = {
          enable = hostRecord.t3codePort != null;
          port = hostRecord.t3codePort;
        };
      };
    }
  ];
}
