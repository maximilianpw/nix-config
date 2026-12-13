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
    {
      custom = {
        cliproxyapi.endpoint = "local";
        herdr.rexWatch.enable = true;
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
