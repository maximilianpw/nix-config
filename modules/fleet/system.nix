{
  currentSystemUser,
  hostInventory,
  isDarwin,
  lib,
  ...
}: let
  enrolledClients = lib.filterAttrs (_: host: host.client != null) hostInventory;
  authorizedKey = host: ''from="${lib.concatStringsSep "," host.client.tailscaleIps}" ${host.client.key}'';
  authorizedKeys = lib.mapAttrsToList (_: authorizedKey) enrolledClients;
  tailnetUsers = [
    "${currentSystemUser}@100.64.0.0/10"
    "${currentSystemUser}@fd7a:115c:a1e0::/48"
  ];
  # Hybrid post-quantum key exchange only, so a recorded session cannot be
  # decrypted later by breaking X25519/ECDH alone. Clients need OpenSSH 9.0+
  # (sntrup) or 9.9+ (ML-KEM).
  kexAlgorithms = [
    "mlkem768x25519-sha256"
    "sntrup761x25519-sha512"
    "sntrup761x25519-sha512@openssh.com"
  ];
  # Only the ED25519 host key is pinned (lib/hosts.nix) and feeds sops on Kim;
  # the default RSA key is never trusted, so do not generate or offer it.
  hostKeyPath = "/etc/ssh/ssh_host_ed25519_key";
in {
  users.users.${currentSystemUser}.openssh.authorizedKeys.keys = authorizedKeys;

  services.openssh =
    {enable = true;}
    // lib.optionalAttrs isDarwin {
      extraConfig = ''
        PasswordAuthentication no
        KbdInteractiveAuthentication no
        PermitRootLogin no
        AuthenticationMethods publickey
        AllowUsers ${lib.concatStringsSep " " tailnetUsers}
        KexAlgorithms ${lib.concatStringsSep "," kexAlgorithms}
        HostKey ${hostKeyPath}
      '';
    }
    // lib.optionalAttrs (!isDarwin) {
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
        AuthenticationMethods = "publickey";
        AllowUsers = tailnetUsers;
        KexAlgorithms = kexAlgorithms;
      };
      hostKeys = [
        {
          type = "ed25519";
          path = hostKeyPath;
        }
      ];
    };
}
