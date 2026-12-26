# Framework firmware measures systemd-boot on both sides of the EFI handoff.
# Use the same strict component view for the install hook and the boot service.
{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.boot.lanzaboote;
  measured = cfg.measuredBoot;
  systemd = "${config.systemd.package}/lib/systemd";
  policy = pkgs.writeShellApplication {
    name = "framework-pcrlock";
    runtimeInputs = [pkgs.coreutils pkgs.jq];
    runtimeEnv = {
      STATIC_COMPONENTS = config.environment.etc.pcrlock.source;
      BOOT_COMPONENTS = measured.pcrlockDirectory;
    };
    text = builtins.readFile ./framework-pcrlock.sh;
  };
  makePolicy = lib.escapeShellArgs (
    [
      (lib.getExe policy)
      "${systemd}/systemd-pcrlock"
      "make-policy"
      "--policy=${measured.pcrlockPolicy}"
      "--location=770"
    ]
    ++ map (n: "--pcr=${toString n}") measured.pcrs
  );
  resumeEntry = pkgs.writeShellApplication {
    name = "hibernate-boot-entry";
    runtimeInputs = [pkgs.coreutils pkgs.jq];
    runtimeEnv = {
      BOOTCTL = lib.getExe' config.systemd.package "bootctl";
      ONESHOT = "/sys/firmware/efi/efivars/LoaderEntryOneShot-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f";
      PIN_MARKER = "/run/hibernate-boot-entry";
    };
    text = builtins.readFile ./hibernate-boot-entry.sh;
  };
  install = esp: let
    args = lib.escapeShellArgs [
      "--public-key=${cfg.publicKeyFile}"
      "--private-key=${cfg.privateKeyFile}"
      "--pcrlock-directory=${measured.pcrlockDirectory}"
      "--protected-system=${cfg.protectedSystem}"
      esp
    ];
  in ''
    ${cfg.installCommand} \
      ${args} /nix/var/nix/profiles/system-*-link
  '';
in {
  config = lib.mkIf (cfg.enable && measured.enable) {
    systemd.services.systemd-pcrlock-make-policy.serviceConfig.ExecStart = lib.mkForce ["" makePolicy];

    # Resume through the same EFI image so PCR 4 matches the restored kernel's
    # event log (nix-community/lanzaboote#628).
    environment.etc."systemd/system-sleep/hibernate-boot-entry".source = lib.getExe resumeEntry;

    # Lanzaboote hardcodes a non-strict make-policy command after install.
    boot.loader.external.installHook = lib.mkForce (pkgs.writeShellScript "install-measured-boot" ''
      set -e
      export PATH=${systemd}:$PATH
      ${lib.concatMapStrings install ([config.boot.loader.efi.efiSysMountPoint] ++ cfg.extraEfiSysMountPoints)}
      exec ${makePolicy}
    '');
  };
}
