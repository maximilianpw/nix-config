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
  session = pam.greetd.rules.session;
  keyring = config.systemd.services.tpm-keyring;
  unlock = lib.head (lib.splitString " " keyring.serviceConfig.ExecStart);
  timer = config.systemd.timers.power-profile-for-source;
  chargeLimit = config.systemd.services.battery-charge-limit;
  sleepLimit = config.systemd.services.battery-charge-limit-sleep;
  fakeSupplies = builtins.replaceStrings ["/sys/class/power_supply"] ["./supplies"];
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
  assert lib.elem "sleep.target" sleepLimit.wantedBy && lib.elem "sleep.target" sleepLimit.before;
  assert sleepLimit.unitConfig.StopWhenUnneeded && sleepLimit.serviceConfig.RemainAfterExit;
  assert config.nix.settings.max-jobs == 2 && config.nix.settings.cores == 4;
  assert config.boot.lanzaboote.enable && !config.boot.loader.systemd-boot.enable;
  assert !config.boot.lanzaboote.allowUnsigned && !config.boot.lanzaboote.autoEnrollKeys.enable;
  assert measuredBoot.enable && measuredBoot.pcrs == [0 4 7] && !measuredBoot.autoCryptenroll.enable;
  assert config.boot.initrd.systemd.tpm2.enable;
  assert lib.elem "tpm2-device=auto" config.boot.initrd.luks.devices.cryptroot.crypttabExtraOpts;
  assert config.boot.resumeDevice == "/dev/pool/swap" && lib.any (swap: swap.device == config.boot.resumeDevice) config.swapDevices;
  assert config.services.logind.settings.Login.HandleLidSwitch == "suspend-then-hibernate";
  assert config.services.logind.settings.Login.HandleLidSwitchExternalPower == "suspend";
  assert config.services.logind.settings.Login.HandleLidSwitchDocked == "ignore";
  assert config.systemd.sleep.settings.Sleep.HibernateDelaySec == "4h";
  assert !pam.hyprlock.fprintAuth && lib.all lidGate ["sudo" "su" "polkit-1" "systemd-run0" "login"];
  assert pam.greetd.rules.auth.login.modulePath == "login";
  assert session.keyring-user.order > session.login.order && session.keyring-user.args == ["quiet" "user" "=" "maxpw"];
  assert session.keyring-unlock.order == session.keyring-user.order + 1 && session.keyring-unlock.control == "optional";
  assert lib.elem "type=open_session" session.keyring-unlock.args && keyring.wantedBy == [];
  assert keyring.serviceConfig.User == "maxpw" && keyring.serviceConfig.ProtectHome == "read-only";
  assert keyring.unitConfig.ConditionSecurity == "uefi-secureboot" && keyring.serviceConfig.LoadCredentialEncrypted == "gnome-keyring-maxpw:/etc/credstore.encrypted/gnome-keyring-maxpw";
  assert home.services.hypridle.enable && idle.general.before_sleep_cmd == "loginctl lock-session";
  assert lib.hasInfix "dpms" (action 900);
  assert lib.assertMsg (home.sops.secrets == {}) "Harry's desktop must not require a user copy of the administrative age key";
    pkgs.runCommand "laptop-regression" {nativeBuildInputs = [pkgs.dbus];} ''
      mkdir -p supplies/BAT1
      limit=supplies/BAT1/charge_control_end_threshold
      apply_limit() (
        ${fakeSupplies chargeLimit.script}
      )
      save_limit() (
        ${fakeSupplies sleepLimit.script}
      )
      restore_limit() (
        ${fakeSupplies sleepLimit.preStop}
      )
      # The driver registers its writable threshold after the battery appears.
      sleep() { echo 100 > "$limit"; }
      apply_limit
      test "$(cat "$limit")" = 80

      # Simulate firmware resetting the threshold during hibernation.
      RUNTIME_DIRECTORY=$PWD/${sleepLimit.serviceConfig.RuntimeDirectory}
      mkdir "$RUNTIME_DIRECTORY"
      save_limit
      echo 100 > "$limit"
      restore_limit
      test "$(cat "$limit")" = 80

      # A manual full-charge override survives sleep, but not a fresh boot.
      echo 100 > "$limit"
      save_limit
      echo 80 > "$limit"
      restore_limit
      test "$(cat "$limit")" = 100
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
      test "$(cat action)" = suspend-then-hibernate
      # Model a PAM daemon with no login password and a separate default
      # collection. Exercise D-Bus activation and GNOME's private unlock API.
      export HOME="$PWD/home" XDG_RUNTIME_DIR="$PWD/run" XDG_DATA_HOME="$PWD/data"
      export GKD=${pkgs.gnome-keyring}/bin/gnome-keyring-daemon
      mkdir -m700 "$HOME" "$XDG_RUNTIME_DIR"
      mkdir -p "$XDG_DATA_HOME/dbus-1/services"
      printf '[D-BUS Service]\nName=org.freedesktop.secrets\nExec=%s --start --foreground --components=secrets\n' \
        "$GKD" > "$XDG_DATA_HOME/dbus-1/services/org.freedesktop.secrets.service"
      private_bus() {
        dbus-run-session --config-file=${pkgs.dbus}/share/dbus-1/session.conf -- bash -ec "$1"
      }
      private_bus '
        printf fixture | "$GKD" --unlock --components=secrets
        "$GKD" --start --components=secrets
      '
      mv data/keyrings/{login,Default_keyring}.keyring
      printf Default_keyring > data/keyrings/default
      private_bus '
        "$GKD" --daemonize --login </dev/null
        locked() {
          ${config.systemd.package}/bin/busctl --address="$DBUS_SESSION_BUS_ADDRESS" get-property \
            org.freedesktop.secrets /org/freedesktop/secrets/collection/Default_5fkeyring \
            org.freedesktop.Secret.Collection Locked
        }
        printf wrong > credential
        if ${unlock} credential; then exit 1; fi
        test "$(locked)" = "b true"
        printf fixture > credential
        ${unlock} credential
        test "$(locked)" = "b false"
      '
      touch "$out"
    ''
