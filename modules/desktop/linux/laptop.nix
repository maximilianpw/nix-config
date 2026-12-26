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

  refreshProfile = "${lib.getExe' config.systemd.package "systemctl"} --no-block restart power-profile-for-source.timer";

  # Framework can register the threshold after the battery's udev add event.
  setChargeLimit = target: ''
    target=${target}
    for attempt in {1..10}; do
      for threshold in /sys/class/power_supply/BAT*/charge_control_end_threshold; do
        [[ -w $threshold ]] || continue
        echo "Setting battery charge limit to $target% (was $(<"$threshold")%)"
        if echo "$target" > "$threshold" && [[ $(<"$threshold") == "$target" ]]; then
          exit 0
        fi
      done
      sleep 1
    done
    echo "Could not set the battery charge limit to $target%" >&2
    exit 1
  '';

  # Services whose fingerprint prompt would otherwise wait on a reader that a
  # closed lid covers (docked, clamshell).
  # greetd runs the login PAM substack on NixOS 26.11.
  fingerprintLidGated = ["sudo" "su" "polkit-1" "systemd-run0" "login"];
in {
  assertions = [
    {
      assertion = config.boot.resumeDevice != "";
      message = "modules/desktop/linux/laptop.nix hibernates on lid close and needs boot.resumeDevice.";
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

    # Wi-Fi, Bluetooth and NVMe default to runtime PM "on" (never suspend).
    udev.extraRules = ''
      ACTION=="add", SUBSYSTEM=="pci", ATTR{power/control}="auto"
      SUBSYSTEM=="power_supply", ATTR{type}=="Mains", ACTION=="change", RUN+="${refreshProfile}"
      SUBSYSTEM=="power_supply", KERNEL=="BAT*", ACTION=="change", ATTR{status}=="Discharging", ATTR{capacity}=="[0-9]|1[0-9]|20", RUN+="${refreshProfile}"
    '';
  };

  systemd = {
    services = {
      battery-charge-limit = {
        description = "Set the laptop battery charge limit";
        wantedBy = ["multi-user.target"];
        wants = ["upower.service"];
        after = ["upower.service"];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = setChargeLimit "80";
      };

      # Hibernation can lose the limit without rerunning the boot service.
      # Restore the pre-sleep value so a manual full charge lasts until reboot.
      battery-charge-limit-sleep = {
        description = "Preserve the battery charge limit across sleep";
        wantedBy = ["sleep.target"];
        before = ["sleep.target"];
        unitConfig.StopWhenUnneeded = true;
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          RuntimeDirectory = "battery-charge-limit";
        };
        script = ''
          for threshold in /sys/class/power_supply/BAT*/charge_control_end_threshold; do
            [[ -w $threshold ]] || continue
            cat "$threshold" > "$RUNTIME_DIRECTORY/threshold"
            exit 0
          done
          echo "Could not read the battery charge limit before sleep" >&2
          exit 1
        '';
        preStop = setChargeLimit ''$(<"$RUNTIME_DIRECTORY/threshold")'';
      };

      # Leave performance opt-in. Normal battery updates should not undo a
      # manual choice. Reapply on source changes and while running low.
      power-profile-for-source = {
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
    };

    # USB-C docks can report several AC changes during one negotiation.
    # Each event resets the delay. Only the timer needs to accept the burst.
    timers.power-profile-for-source = {
      description = "Wait for laptop power to settle";
      unitConfig.StartLimitIntervalSec = 0;
      timerConfig = {
        OnActiveSec = "3s";
        AccuracySec = "250ms";
        RemainAfterElapse = false;
      };
    };

    sleep.settings.Sleep.HibernateDelaySec = "4h";
  };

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
