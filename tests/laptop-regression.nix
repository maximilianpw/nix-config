{
  config,
  lib,
  pkgs,
}: let
  home = config.home-manager.users.maxpw;
  idle = home.services.hypridle.settings;
  action = timeout: (lib.findFirst (rule: rule.timeout == timeout) (throw "Missing Hypridle timer ${toString timeout}") idle.listener).on-timeout;
  pam = config.security.pam.services;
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
  assert config.nix.settings.max-jobs == 2 && config.nix.settings.cores == 4;
  assert config.boot.initrd.luks.devices ? cryptroot;
  assert config.boot.resumeDevice == "/dev/pool/swap" && lib.any (swap: swap.device == config.boot.resumeDevice) config.swapDevices;
  assert config.services.logind.settings.Login.HandleLidSwitch == "suspend-then-hibernate";
  assert config.services.logind.settings.Login.HandleLidSwitchDocked == "ignore";
  assert !pam.hyprlock.fprintAuth && lib.all lidGate ["sudo" "su" "polkit-1" "systemd-run0" "login"];
  assert pam.greetd.rules.auth.login.modulePath == "login";
  assert home.services.hypridle.enable && idle.general.before_sleep_cmd == "loginctl lock-session";
  assert action 600 == "loginctl lock-session" && lib.hasInfix "dpms" (action 900);
  assert lib.assertMsg (home.sops.secrets == {}) "Harry's desktop must not require a user copy of the administrative age key";
    pkgs.runCommand "laptop-regression" {} ''
      mkdir -p supplies/BAT1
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
