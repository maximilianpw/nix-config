{pkgs, ...}: {
  home.packages = [
    (pkgs.writeShellApplication {
      name = "npmrc-token";
      text = builtins.readFile ./npmrc-token.sh;
    })
    (pkgs.writeShellApplication {
      name = "dcompose";
      text = ''
        # APFS is case-insensitive, so ~/Local/vev and ~/local/vev are the same tree.
        cwd=$(pwd -P)
        vev_root="$HOME/local/vev"
        case "''${cwd,,}/" in
          "''${vev_root,,}/"*) exec npmrc-token docker compose "$@" ;;
        esac
        exec docker compose "$@"
      '';
    })
  ];
}
