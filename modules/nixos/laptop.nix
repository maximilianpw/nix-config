# Battery-powered hosts: power profiles, and a closed lid that suspends then
# falls through to hibernation so an unplugged laptop cannot drain overnight.
# The machine must provide the encrypted swap it resumes from.
{
  config,
  lib,
  pkgs,
  ...
}: let
  powerprofilesctl = lib.getExe' config.services.power-profiles-daemon.package "powerprofilesctl";

  # Services whose fingerprint prompt would otherwise wait on a reader that a
  # closed lid covers (docked, clamshell).
  fingerprintLidGated = ["sudo" "su" "polkit-1" "systemd-run0" "login" "greetd"];
in {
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

    # Stop charging at 80% to slow battery wear; write 100 to the same sysfs
    # file for a one-off full charge (it resets at the next boot).
    udev.extraRules = ''
      SUBSYSTEM=="power_supply", KERNEL=="BAT*", ATTR{charge_control_end_threshold}="80"
      SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ACTION=="change", RUN+="${lib.getExe' config.systemd.package "systemctl"} --no-block start power-profile-for-source.service"
    '';
  };

  # Performance on AC, balanced on battery: re-applied at boot and on every
  # plug or unplug, so a manual choice lasts until the power source changes.
  systemd.services.power-profile-for-source = {
    description = "Match the power profile to the power source";
    after = ["power-profiles-daemon.service"];
    requires = ["power-profiles-daemon.service"];
    wantedBy = ["multi-user.target"];
    serviceConfig.Type = "oneshot";
    script = ''
      profile=balanced
      for supply in /sys/class/power_supply/*; do
        if [ "$(cat "$supply/type")" = Mains ] && [ "$(cat "$supply/online")" = 1 ]; then
          profile=performance
        fi
      done
      exec ${powerprofilesctl} set "$profile"
    '';
  };

  systemd.sleep.settings.Sleep.HibernateDelaySec = "2h";

  # With the lid shut, skip straight past pam_fprintd to the password. The
  # rule jumps exactly one module, so it must exist only where fprintd is that
  # next module; elsewhere it would skip pam_unix instead.
  security.pam.services = lib.genAttrs fingerprintLidGated (name: let
    fprintd = config.security.pam.services.${name}.rules.auth.fprintd;
  in {
    rules.auth.lid-closed-skips-fingerprint = {
      inherit (fprintd) enable;
      order = fprintd.order - 1;
      control = "[success=1 default=ignore]";
      modulePath = "${config.security.pam.package}/lib/security/pam_exec.so";
      args = ["quiet" "${lib.getExe pkgs.gnugrep}" "-qs" "closed" "/proc/acpi/button/lid/LID0/state"];
    };
  });
}
