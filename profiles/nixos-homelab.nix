# Headless NixOS server (kim): homelab services come from machines/kim.nix;
# this adds the local CLIProxyAPI server, unattended agent work and host-key
# sops decryption.
{
  homelab,
  hostRecord,
  ...
}: {
  imports = [
    ./nixos-base.nix
    ../modules/agent-tools/nixos.nix
    ../modules/himalaya/nixos.nix
    ../modules/nixos/keyboard.nix
    ../modules/nixos/networking.nix
    ../modules/onepassword/nixos.nix
    ../modules/ssh/nixos.nix
    ../modules/user-account/sops-password.nix
  ];

  custom.sops.keySource = "host";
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
