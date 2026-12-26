{
  currentSystemUser,
  homelab,
  isLinuxDesktop,
  lib,
  ...
}: {
  sops.secrets = lib.mkIf (!isLinuxDesktop) (let
    key = {
      owner = currentSystemUser;
      mode = "0600";
    };
  in {
    github-ssh-private-key = key;
    tangled-ssh-private-key = key // {sopsFile = ../../../secrets/tangled-ssh.yaml;};
  });

  programs.ssh.knownHosts = {
    # Checked from both hosts for tangled.org and against the knot's loopback listener.
    "tangled.org".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII2UShEm/FFPmYZUizaPnIqOJuynoCQpcLhl5PPHd02n";
    ${homelab.publicEndpoints.knot.host}.publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP9oLb6ZCKoRWsKyEQh+6Pk05DeOmoZVTrvBrJhjnEru";

    # Private flake inputs are fetched over SSH non-interactively (direnv, nix
    # flake archive), so GitHub's host key cannot wait on a TOFU prompt.
    # Source: https://api.github.com/meta (ssh_keys).
    "github.com".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
  };
}
