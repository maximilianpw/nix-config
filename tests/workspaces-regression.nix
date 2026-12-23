# The workspaces CLI's own suite against real JJ and Git repositories. It covers
# checkout cleanup, which the package build does not run.
{
  lib,
  pkgs,
  package,
}: let
  root = ../packages/workspaces;
in
  package.overrideAttrs (old: {
    pname = "workspaces-regression";
    src = lib.fileset.toSource {
      inherit root;
      fileset = lib.fileset.unions (map (path: root + "/${path}") ["src" "tests" "package.json" "bun.lock" "tsconfig.json"]);
    };
    nativeBuildInputs = old.nativeBuildInputs ++ [pkgs.git pkgs.jujutsu pkgs.lsof];
    bunInstallFlags = lib.remove "--production" old.bunInstallFlags;
    buildPhase = ''
      runHook preBuild
      bun node_modules/typescript/bin/tsc --noEmit
      printf '%s\n' tests/*.test.ts | xargs -P 6 -I{} bun test --timeout 30000 ./{}
      runHook postBuild
    '';
    installPhase = "touch $out";
  })
