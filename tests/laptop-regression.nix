{
  config,
  lib,
  pkgs,
}: let
  home = config.home-manager.users.maxpw;
  idle = home.services.hypridle.settings;
  action = timeout: (lib.findFirst (rule: rule.timeout == timeout) (throw "Missing Hypridle timer ${toString timeout}") idle.listener).on-timeout;
  pam = config.security.pam.services;
  measuredBoot = config.boot.lanzaboote.measuredBoot;
  timer = config.systemd.timers.power-profile-for-source;
  chargeLimit = config.systemd.services.battery-charge-limit;
  chargeScript = builtins.replaceStrings ["/sys/class/power_supply"] ["./supplies"] chargeLimit.script;
  lidGate = name: let
    rules = pam.${name}.rules.auth;
    gate = rules.lid-closed-skips-fingerprint;
  in
    gate.enable && rules.fprintd.enable && gate.order + 1 == rules.fprintd.order;
  profileScript =
    builtins.replaceStrings
    [
      (lib.getExe' config.systemd.package "systemd-ac-power")
      (lib.getExe' config.services.power-profiles-daemon.package "powerprofilesctl")
      "/sys/class/power_supply"
    ]
    ["test \"$ac\" = yes" "echo" "./supplies"]
    config.systemd.services.power-profile-for-source.script;
in
  assert config.programs.hyprland.withUWSM && config.services.greetd.enable;
  assert config.services.thermald.enable && config.services.power-profiles-daemon.enable && !config.services.tlp.enable;
  assert config.systemd.services.power-profile-for-source.wantedBy == ["graphical.target"];
  assert lib.hasInfix "--no-block restart power-profile-for-source.timer" config.services.udev.extraRules;
  assert !lib.hasInfix "start power-profile-for-source.service" config.services.udev.extraRules;
  assert timer.unitConfig.StartLimitIntervalSec == 0 && timer.timerConfig.OnActiveSec == "3s";
  assert chargeLimit.serviceConfig.RemainAfterExit && lib.elem "upower.service" chargeLimit.after;
  assert config.nix.settings.max-jobs == 2 && config.nix.settings.cores == 4;
  assert config.boot.lanzaboote.enable && !config.boot.loader.systemd-boot.enable;
  assert !config.boot.lanzaboote.allowUnsigned && !config.boot.lanzaboote.autoEnrollKeys.enable;
  assert measuredBoot.enable && measuredBoot.pcrs == [0 4 7] && !measuredBoot.autoCryptenroll.enable;
  assert config.boot.initrd.systemd.tpm2.enable;
  assert lib.elem "tpm2-device=auto" config.boot.initrd.luks.devices.cryptroot.crypttabExtraOpts;
  assert config.boot.resumeDevice == "/dev/pool/swap" && lib.any (swap: swap.device == config.boot.resumeDevice) config.swapDevices;
  assert config.services.logind.settings.Login.HandleLidSwitch == "suspend-then-hibernate";
  assert config.services.logind.settings.Login.HandleLidSwitchDocked == "ignore";
  assert !pam.hyprlock.fprintAuth && lib.all lidGate ["sudo" "su" "polkit-1" "systemd-run0" "login"];
  assert pam.greetd.rules.auth.login.modulePath == "login";
  assert home.services.hypridle.enable && idle.general.before_sleep_cmd == "loginctl lock-session";
  assert lib.hasInfix "dpms" (action 900);
  assert lib.assertMsg (home.sops.secrets == {}) "Harry's desktop must not require a user copy of the administrative age key";
    pkgs.runCommand "laptop-regression" {} ''
      mkdir -p supplies/BAT1
      limit=supplies/BAT1/charge_control_end_threshold
      apply_limit() (
        ${chargeScript}
      )
      # The driver registers its writable threshold after the battery appears.
      sleep() { echo 100 > "$limit"; }
      apply_limit
      test "$(cat "$limit")" = 80
      rm "$limit"
      sleep() { :; }
      if apply_limit; then
        echo "Missing charge control went undetected" >&2
        exit 1
      fi
      unset -f sleep

      profile() (
        ac=$1
        echo "$2" > supplies/BAT1/capacity
        ${profileScript}
      )
      test "$(profile yes 80)" = "set balanced"
      test "$(profile yes 10)" = "set balanced"
      test "$(profile no 21)" = "set balanced"
      test "$(profile no 20)" = "set power-saver"

      busctl() { echo "$power"; }
      loginctl() { echo "$*"; }
      idle_lock() {
        ${action 600}
      }
      test -z "$(power="b false" idle_lock)"
      test "$(power="b true" idle_lock)" = lock-session
      test "$(power="" idle_lock)" = lock-session

      systemctl() { echo "$*" > action; }
      idle_timeout() {
        ${action 3600}
      }
      power="b false" idle_timeout || true
      test ! -e action
      power="" idle_timeout || true
      test ! -e action
      power="b true" idle_timeout
      test "$(cat action)" = hibernate
      touch "$out"
    ''
