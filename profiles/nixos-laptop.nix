# Portable NixOS workstation (harry): the Hyprland desktop comes from the
# host's linuxDesktop capability; this adds laptop power handling, a sops
# login password, and the system secrets desktop Home Manager modules read.
{homelab, ...}: {
  imports = [
    ./nixos-base.nix
    ../modules/agent-tools/nixos.nix
    ../modules/himalaya/nixos.nix
    ../modules/nixos/keyboard.nix
    ../modules/nixos/laptop.nix
    ../modules/nixos/networking.nix
    ../modules/onepassword/nixos.nix
    ../modules/ssh/nixos.nix
    ../modules/user-account/sops-password.nix
  ];

  custom.sops.keySource = "host";

  # Rex has no Linux app; herdr-rex opens Kim's and joyce's Rex sessions in
  # Herdr. joyce-rex is the Tailscale node the Rex app on joyce runs, which
  # serves HTTPS on 443.
  home-manager.sharedModules = [
    {
      services.poweralertd.enable = true;

      custom.herdr.rexSettings = {
        default = "kim";
        servers = {
          kim = "http://kim.${homelab.tailnetDomain}:7297";
          joyce = "https://joyce-rex.${homelab.tailnetDomain}";
        };
      };
    }
  ];
}
