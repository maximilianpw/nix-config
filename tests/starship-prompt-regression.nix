{
  lib,
  pkgs,
  home,
}: let
  src = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ./starship-prompt-test.py
      ../users/maxpw/files/managed/.config/starship.toml
      ../modules/terminal/shells/jj-prompt.toml
    ];
  };
in
  pkgs.runCommand "starship-prompt-regression" {
    nativeBuildInputs = [home.programs.starship.package home.programs.jujutsu.package home.programs.git.package pkgs.python3];
  } ''
    HOME=$TMPDIR python3 ${src}/tests/starship-prompt-test.py
    touch "$out"
  ''
