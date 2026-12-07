# NixOS inside WSL (cuno): a development node without homelab services or a
# login password; secrets decrypt with the admin age key.
{pkgs, ...}: {
  imports = [./nixos-base.nix];

  # WSL exports system desktop entries to the Windows Start menu.
  environment.systemPackages = [pkgs.opencode2-desktop];

  custom.sops.keySource = "user";
}
