{
  currentSystemUser,
  isLinuxDesktop,
  lib,
  ...
}: {
  # Headless hosts have no 1Password agent, so GitHub SSH uses a sops key.
  sops.secrets.github-ssh-private-key = lib.mkIf (!isLinuxDesktop) {
    owner = currentSystemUser;
    mode = "0600";
  };

  # Private flake inputs are fetched over SSH non-interactively (direnv, nix
  # flake archive), so GitHub's host key cannot wait on a TOFU prompt.
  # Source: https://api.github.com/meta (ssh_keys).
  programs.ssh.knownHosts."github.com".publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl";
}
