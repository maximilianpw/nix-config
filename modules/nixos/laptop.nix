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

  refreshProfile = "${lib.getExe' config.systemd.package "systemctl"} --no-block start power-profile-for-source.service";

  # Services whose fingerprint prompt would otherwise wait on a reader that a
  # closed lid covers (docked, clamshell).
  # greetd runs the login PAM substack on NixOS 26.11.
  fingerprintLidGated = ["sudo" "su" "polkit-1" "systemd-run0" "login"];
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
      SUBSYSTEM=="power_supply", KERNEL=="BAT*", ACTION=="add", ATTR{charge_control_end_threshold}="80"
      SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ACTION=="change", RUN+="${refreshProfile}"
      SUBSYSTEM=="power_supply", KERNEL=="BAT*", ACTION=="change", ATTR{status}=="Discharging", ATTR{capacity}=="[0-9]|1[0-9]|20", RUN+="${refreshProfile}"
    '';
  };

  # Leave performance opt-in. Normal battery updates should not undo a
  # manual choice. Reapply on source changes and while running low.
  systemd.services.power-profile-for-source = {
    description = "Match the power profile to the power source";
    after = ["power-profiles-daemon.service"];
    requires = ["power-profiles-daemon.service"];
    # The daemon starts after multi-user.target. Pulling this service into
    # that target would make the target wait for itself.
    wantedBy = ["graphical.target"];
    serviceConfig.Type = "oneshot";
    script = ''
      profile=balanced
      if ! ${lib.getExe' config.systemd.package "systemd-ac-power"}; then
        for battery in /sys/class/power_supply/BAT*; do
          if [[ -r $battery/capacity ]] && (( $(<"$battery/capacity") <= 20 )); then
            profile=power-saver
          fi
        done
      fi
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
