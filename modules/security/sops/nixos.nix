{
  config,
  currentSystemUser,
  lib,
  ...
}: {
  options.custom.sops.keySource = lib.mkOption {
    type = lib.types.enum ["host" "user"];
    description = "Age identity for system secrets: the host's own key, or the admin key restored from 1Password.";
  };

  config.sops = {
    defaultSopsFile = ../../../secrets/secrets.yaml;
    age =
      if config.custom.sops.keySource == "host"
      then {
        # Holds the host's own post-quantum identity (a second recipient in
        # .sops.yaml that never leaves the host). SSH host keys cannot be
        # post-quantum recipients, so do not derive an identity from them.
        keyFile = "/var/lib/sops-nix/key.txt";
        sshKeyPaths = [];
      }
      else {
        keyFile = "/home/${currentSystemUser}/.config/sops/age/keys.txt";
      };
  };
}
