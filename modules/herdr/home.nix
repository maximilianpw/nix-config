{
  config,
  homeFiles,
  inputs,
  lib,
  pkgs,
  ...
}: let
  herdr = inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default;

  # The Rex actions ported to Herdr custom commands; config.toml binds them.
  script = name: runtimeInputs:
    pkgs.writeShellApplication {
      inherit name runtimeInputs;
      text = ''
        exec ${lib.getExe pkgs.bash} ${./${name}.sh} "$@"
      '';
    };
in {
  home.packages = [
    herdr
    (script "herdr-project-open" [herdr pkgs.coreutils pkgs.fzf pkgs.jq pkgs.zoxide])
    (script "herdr-run-split" [herdr pkgs.coreutils pkgs.jq])
    (script "herdr-agents-fanout" [herdr pkgs.coreutils pkgs.jq pkgs.workspaces])
  ];

  # Herdr writes onboarding and Settings changes back to this file, so it
  # links to the checkout, not the store.
  xdg.configFile."herdr/config.toml".source = homeFiles.mkRepoSource config.home.homeDirectory "users/maxpw/files/editable/.config/herdr/config.toml";
}
