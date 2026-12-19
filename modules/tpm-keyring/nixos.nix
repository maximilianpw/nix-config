{
  config,
  currentSystemUser,
  pkgs,
  ...
}: let
  inherit (config.systemd) package;
  credential = "gnome-keyring-${currentSystemUser}";
  encrypted = "/etc/credstore.encrypted/${credential}";
  unlock =
    pkgs.runCommandCC "unlock-default-keyring" {
      nativeBuildInputs = [pkgs.pkg-config];
      buildInputs = [pkgs.libsecret];
    } ''
      mkdir -p $out/bin
      $CC -Wall -Wextra -Werror \
        -DKEYRING_DAEMON='"${pkgs.gnome-keyring}/bin/.gnome-keyring-daemon-wrapped"' \
        ${./unlock.c} -o $out/bin/unlock-default-keyring $(pkg-config --cflags --libs libsecret-1)
    '';
  session = config.security.pam.services.greetd.rules.session;
  pam = "${config.security.pam.package}/lib/security";
in {
  # The greeter itself also opens a session. Only trigger for the actual
  # desktop user, after login has established the user bus and keyring daemon.
  security.pam.services.greetd.rules.session = {
    keyring-user = {
      order = session.login.order + 1;
      control = "[success=ignore default=1]";
      modulePath = "${pam}/pam_succeed_if.so";
      args = ["quiet" "user" "=" currentSystemUser];
    };
    keyring-unlock = {
      order = session.keyring-user.order + 1;
      control = "optional";
      modulePath = "${pam}/pam_exec.so";
      args = [
        "type=open_session"
        "quiet"
        "${pkgs.coreutils}/bin/env"
        "-i"
        "${package}/bin/systemctl"
        "--no-ask-password"
        "start"
        "tpm-keyring.service"
      ];
    };
  };

  systemd.services.tpm-keyring = {
    description = "Unlock the default GNOME keyring after desktop login";
    unitConfig = {
      ConditionPathExists = encrypted;
      ConditionSecurity = "uefi-secureboot";
    };
    serviceConfig = {
      Type = "oneshot";
      User = currentSystemUser;
      LoadCredentialEncrypted = "${credential}:${encrypted}";
      ExecStart = "${unlock}/bin/unlock-default-keyring %d/${credential}";
      TimeoutStartSec = "6s";
      NoNewPrivileges = true;
      PrivateTmp = true;
      ProtectSystem = "strict";
      # The session bus lives under /run/user, which ProtectHome=yes hides.
      ProtectHome = "read-only";
      LimitCORE = 0;
    };
  };

  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "tpm-keyring-enroll";
      runtimeInputs = [pkgs.coreutils package];
      runtimeEnv.KEYRING_CREDENTIAL = encrypted;
      text = builtins.readFile ./enroll.sh;
    })
  ];
}
