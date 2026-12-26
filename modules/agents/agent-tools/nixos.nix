{
  currentSystemUser,
  pkgs,
  ...
}: {
  # Hosts with system-level sops hold the key here; modules/agents/agent-tools/home.nix
  # declares it through Home Manager sops elsewhere.
  sops.secrets.linear-api-key = {
    owner = currentSystemUser;
    mode = "0400";
  };

  # For coding agents: they write scripts that start with #!/bin/bash, and
  # NixOS only provides /bin/sh.
  systemd.tmpfiles.rules = ["L+ /bin/bash - - - - ${pkgs.bashInteractive}/bin/bash"];
}
