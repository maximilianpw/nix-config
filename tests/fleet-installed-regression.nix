{
  cuno,
  fleetPackages,
  harry,
  joyce,
  kim,
  lib,
  pkgs,
}: let
  expect = import ./lib/expect.nix {inherit lib;};
  kimPackage = fleetPackages.x86_64-linux.fleet;
  joycePackage = fleetPackages.aarch64-darwin.fleet;
  kimFleet = kim.programs.fleet;
  joyceFleet = joyce.programs.fleet;
  fleetPackageCount = config:
    lib.count (package: lib.getName package == "fleet") config.home.packages;
  kimFleetAgents =
    lib.filterAttrs
    (name: _: lib.hasPrefix "fleet-tunnel-" name)
    kim.launchd.agents;
  fleetAgents =
    lib.filterAttrs
    (name: _: lib.hasPrefix "fleet-tunnel-" name)
    joyce.launchd.agents;
  agent3000 = fleetAgents."fleet-tunnel-3000";
  agent5173 = fleetAgents."fleet-tunnel-5173";
  mockFleet = pkgs.writeShellScriptBin "fleet" ''
    echo "$*:''${CUA_DRIVER_RS_ENABLE_WAYLAND:-}:''${WAYLAND_DISPLAY:-}"
  '';
  mockSystemctl = pkgs.writeShellScriptBin "systemctl" ''
    echo '{"WAYLAND_DISPLAY":"wayland-7"}'
  '';
  kimConfig = pkgs.writeText "fleet-kim-config.toml" kim.xdg.configFile."fleet/config.toml".text;
  joyceConfig = pkgs.writeText "fleet-joyce-config.toml" joyce.xdg.configFile."fleet/config.toml".text;
in
  assert lib.assertMsg (
    kimFleet.enable
    && kimFleet.package == kimPackage
    && fleetPackageCount kim == 1
  )
  "Kim must install exactly one Fleet package from the pinned Fleet input";
  assert lib.assertMsg (
    joyceFleet.enable
    && joyceFleet.package == joycePackage
    && fleetPackageCount joyce == 1
  )
  "Joyce must install exactly one Fleet package from the pinned Fleet input";
  assert expect.all "Installed Fleet settings must generate the runtime config for each current host" [
    (kimFleet.settings.current_host == "kim")
    (joyceFleet.settings.current_host == "joyce")
    (kim.xdg.configFile ? "fleet/config.toml")
    (joyce.xdg.configFile ? "fleet/config.toml")
  ];
  assert expect.all "Fleet checkout roots follow the target host, not the client" [
    (kimFleet.settings.hosts.kim.repo_roots == ["~/src"])
    (kimFleet.settings.hosts.joyce.repo_roots == ["~/local"])
    (joyceFleet.settings.hosts.kim.repo_roots == ["~/src"])
    (joyceFleet.settings.hosts.joyce.repo_roots == ["~/local"])
  ];
  assert expect.all "Fleet desktop tools belong to interactive clients only" [
    (!(kim.agents.defaults.mcpServers ? computer))
    (!(kim.agents.pi.mcpServers ? computer))
    (lib.all (home: home.agents.pi.mcpServers.computer.command == home.agents.defaults.mcpServers.computer.command) [harry joyce cuno])
    (kim.agents.defaults.skills.sources ? remote-development)
    (joyce.agents.defaults.skills.sources ? remote-development)
  ];
  assert lib.assertMsg (kimFleetAgents == {})
  "Kim must not install launchd Fleet agents";
  assert expect.all "Joyce must use the packaged runner while preserving the managed launchd labels" [
    (builtins.attrNames fleetAgents == ["fleet-tunnel-3000" "fleet-tunnel-5173"])
    (agent3000.config.Label == "org.nix-community.home.fleet-tunnel-3000")
    (agent5173.config.Label == "org.nix-community.home.fleet-tunnel-5173")
    (lib.hasPrefix "${joycePackage}/bin/fleet-tunnel-runner" (builtins.head agent3000.config.ProgramArguments))
    (lib.hasPrefix "${joycePackage}/bin/fleet-tunnel-runner" (builtins.head agent5173.config.ProgramArguments))
  ];
    pkgs.runCommand "fleet-installed-regression" {
      nativeBuildInputs = [kimPackage];
      inherit joyceConfig kimConfig;
      localComputer = harry.agents.pi.mcpServers.computer.command;
      remoteComputer = cuno.agents.pi.mcpServers.computer.command;
    } ''
      fleet --config "$kimConfig" config validate
      fleet --config "$joyceConfig" config validate

      # Exercise the installed wrappers without connecting to a desktop.
      export PATH="${lib.makeBinPath [mockFleet mockSystemctl]}:$PATH"
      test "$("$localComputer")" = 'computer harry:1:wayland-7'
      test "$(WAYLAND_DISPLAY=wayland-2 "$localComputer")" = 'computer harry:1:wayland-2'
      test "$("$remoteComputer")" = 'computer joyce::'
      if FLEET_UNATTENDED=1 "$localComputer"; then
        echo "Unattended work must not reach the desktop" >&2
        exit 1
      fi
      touch "$out"
    ''
