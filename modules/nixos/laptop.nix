# Battery-powered hosts: power profiles, and a closed lid that suspends then
# falls through to hibernation so an unplugged laptop cannot drain overnight.
# The machine must provide the encrypted swap it resumes from.
{config, ...}: {
  assertions = [
    {
      assertion = config.boot.resumeDevice != "";
      message = "modules/nixos/laptop.nix hibernates on lid close and needs boot.resumeDevice.";
    }
  ];

  services = {
    # What Framework ships on its Ubuntu-certified Intel boards; enabling it
    # also turns off the TLP default from nixos-hardware's laptop profile.
    power-profiles-daemon.enable = true;
    thermald.enable = true;
    upower.enable = true;

    logind.settings.Login = {
      HandleLidSwitch = "suspend-then-hibernate";
      HandleLidSwitchExternalPower = "suspend";
      HandleLidSwitchDocked = "ignore";
    };
  };

  systemd.sleep.settings.Sleep.HibernateDelaySec = "2h";
}
