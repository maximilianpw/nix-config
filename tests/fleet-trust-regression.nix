{
  configs,
  hosts,
  lib,
  pkgs,
}: let
  enrolled = lib.filterAttrs (_: host: host.client != null) hosts;
  expectedKeys =
    lib.mapAttrsToList (_: host: ''from="${lib.concatStringsSep "," host.client.tailscaleIps}" ${host.client.key}'')
    enrolled;
  configuredKeys = map (entry: entry.config.users.users.${entry.user}.openssh.authorizedKeys.keys) configs;
  tailnetUsers = user: [
    "${user}@100.64.0.0/10"
    "${user}@fd7a:115c:a1e0::/48"
  ];
  postQuantumKex = [
    "mlkem768x25519-sha256"
    "sntrup761x25519-sha512"
    "sntrup761x25519-sha512@openssh.com"
  ];
  hostKeyPath = "/etc/ssh/ssh_host_ed25519_key";
  hasBothAddressFamilies = host:
    lib.any (lib.hasPrefix "100.") host.client.tailscaleIps
    && lib.any (lib.hasPrefix "fd7a:115c:a1e0:") host.client.tailscaleIps;
  linuxPolicyMatches = entry: let
    settings = entry.config.services.openssh.settings;
  in
    settings.AllowUsers
    == tailnetUsers entry.user
    && settings.AuthenticationMethods == "publickey"
    && !settings.PasswordAuthentication
    && !settings.KbdInteractiveAuthentication
    && settings.PermitRootLogin == "no";
  linuxCryptoMatches = entry: let
    openssh = entry.config.services.openssh;
  in
    openssh.settings.KexAlgorithms
    == postQuantumKex
    && map (key: {inherit (key) type path;}) openssh.hostKeys
    == [
      {
        type = "ed25519";
        path = hostKeyPath;
      }
    ];
  tailscalePolicyMatches = entry:
    builtins.elem "--ssh=false" entry.config.services.tailscale.extraSetFlags
    && !(builtins.elem "--ssh" entry.config.services.tailscale.extraSetFlags)
    && !(builtins.elem "--ssh=true" entry.config.services.tailscale.extraSetFlags)
    && entry.config.systemd.services.tailscaled.environment.TS_SSH_DISABLE_FORWARDING == "1"
    && lib.hasInfix "--ssh=false" entry.config.systemd.services.tailscaled-set.script;
  darwinPolicyMatches = entry: let
    config = entry.config.services.openssh.extraConfig;
  in
    lib.all (lib.flip lib.hasInfix config) [
      "PasswordAuthentication no"
      "KbdInteractiveAuthentication no"
      "PermitRootLogin no"
      "AuthenticationMethods publickey"
      "AllowUsers ${lib.concatStringsSep " " (tailnetUsers entry.user)}"
      "KexAlgorithms ${lib.concatStringsSep "," postQuantumKex}"
      "HostKey ${hostKeyPath}"
    ];
in
  assert lib.assertMsg (builtins.length configs == builtins.length (builtins.attrNames hosts))
  "Fleet trust regression must cover every inventory host";
  assert lib.assertMsg (lib.all hasBothAddressFamilies (builtins.attrValues enrolled))
  "Every enrolled Fleet client must declare Tailscale IPv4 and IPv6 addresses";
  assert lib.assertMsg (lib.all (keys: keys == expectedKeys) configuredKeys)
  "Every Fleet server must receive exactly the same derived enrolled-client key set";
  assert lib.assertMsg (lib.all (entry:
    if entry.isDarwin
    then darwinPolicyMatches entry
    else linuxPolicyMatches entry)
  configs)
  "Every Fleet server must enforce key-only tailnet-source SSH policy";
  assert lib.assertMsg (lib.all linuxCryptoMatches (builtins.filter (entry: !entry.isDarwin) configs))
  "Every NixOS Fleet server must offer only hybrid post-quantum key exchange and only its pinned ED25519 host key";
  assert lib.assertMsg (lib.all tailscalePolicyMatches (builtins.filter (entry: !entry.isDarwin) configs))
  "Every NixOS Fleet server must disable embedded Tailscale SSH and its forwarding without restricting OpenSSH";
    pkgs.runCommand "fleet-trust-regression" {} ''
      touch "$out"
    ''
