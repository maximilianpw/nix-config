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
  generations = pkgs.writeShellApplication {
    name = "boot-generations";
    runtimeInputs = [pkgs.coreutils];
    runtimeEnv.BOOT_COMPONENTS = measured.pcrlockDirectory;
    text = builtins.readFile ./boot-generations.sh;
  };
  install = esp: let
    args = lib.escapeShellArgs [
      "--public-key=${cfg.publicKeyFile}"
      "--private-key=${cfg.privateKeyFile}"
      "--pcrlock-directory=${measured.pcrlockDirectory}"
      esp
    ];
  in ''
    ${cfg.installCommand} \
      ${args} "''${links[@]}"
  '';
in {
  config = lib.mkIf (cfg.enable && measured.enable) {
    systemd.services.systemd-pcrlock-make-policy.serviceConfig.ExecStart = lib.mkForce ["" makePolicy];

    # Lanzaboote 1.2 hardcodes its non-strict make-policy command after install.
    boot.loader.external.installHook = lib.mkForce (pkgs.writeShellScript "install-measured-boot" ''
      set -e
      selected=$(${lib.getExe generations} /nix/var/nix/profiles /run/booted-system \
        /sys/firmware/efi/efivars/LoaderEntrySelected-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f ${toString cfg.configurationLimit})
      mapfile -t links <<<"$selected"
      export PATH=${systemd}:$PATH
      ${lib.concatMapStrings install ([config.boot.loader.efi.efiSysMountPoint] ++ cfg.extraEfiSysMountPoints)}
      exec ${makePolicy}
    '');
  };
}
