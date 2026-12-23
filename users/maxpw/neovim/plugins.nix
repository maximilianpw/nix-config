# Every Neovim plugin, keyed by the name lz.n loads it by (its pack directory).
#
# Pure-Lua plugins are built from the exact commits in plugin-pins.json (refresh
# with scripts/dev/nvim-plugin-pins.sh).
# Plugins with native code or generated grammars come from the pinned nixpkgs
# package set instead, so Nix builds their libraries and parsers as one
# compatible set rather than mixing a locked Lua revision with a different
# native build.
{
  lib,
  pkgs,
}: let
  inherit (pkgs) vimPlugins;

  pins = lib.importJSON ./plugin-pins.json;

  # Plugin dependency edges are expressed in Lua (packadd / trigger_load), not
  # in nixpkgs metadata. Dropping them keeps nixpkgs from adding a second copy
  # of a library under the same pack name. `//` leaves the derivation intact.
  withoutDeps = plugin: plugin // {dependencies = [];};

  pinned =
    lib.mapAttrs (
      name: pin:
        pkgs.vimUtils.buildVimPlugin {
          pname = name;
          version = "0-unstable-${builtins.substring 0 12 pin.rev}";
          src = pkgs.fetchFromGitHub {
            inherit (pin) owner repo rev hash;
          };
          # Behavior is covered by users/maxpw/neovim/tests; nixpkgs' module
          # require checks assume its own dependency graph.
          doCheck = false;
          meta.homepage = "https://github.com/${pin.owner}/${pin.repo}";
        }
    )
    (removeAttrs pins ["tree-sitter-blood"]);

  # Neither nvim-treesitter nor nixpkgs packages Blood yet. Drop this and
  # config/after/queries/blood once nvim-treesitter ships the language.
  bloodGrammar = let
    pin = pins."tree-sitter-blood";
  in
    pkgs.neovimUtils.grammarToPlugin (pkgs.tree-sitter.buildGrammar {
      language = "blood";
      version = "0.1.0+${builtins.substring 0 12 pin.rev}";
      src = pkgs.fetchFromGitHub {
        inherit (pin) owner repo rev hash;
      };
      # The other upstream queries use Zed's captures. Its indents.scm would
      # make nvim-treesitter's indentexpr put every line in column 0.
      postInstall = ''
        find "$out/queries" -type f ! -name highlights.scm -delete
      '';
    });

  nixpkgsParsers = [
    "bash"
    "c"
    "cpp"
    "css"
    "diff"
    "dockerfile"
    "fish"
    "git_rebase"
    "gitcommit"
    "html"
    "javascript"
    "json"
    "lua"
    "luadoc"
    "make"
    "markdown"
    "markdown_inline"
    "nix"
    "nu"
    "python"
    "query"
    "regex"
    "rust"
    "toml"
    "tsx"
    "typescript"
    "vim"
    "vimdoc"
    "yaml"
  ];

  treesitterWithGrammars = vimPlugins.nvim-treesitter.withPlugins (
    grammars: map (name: grammars.${name}) nixpkgsParsers
  );

  # Grammars plus their query plugins, including inherited query languages such
  # as ecma/jsx for javascript and tsx.
  treesitterRuntime = let
    closure = plugins:
      lib.unique (lib.concatMap (p: [p] ++ closure (p.dependencies or [])) plugins);
  in
    map withoutDeps (closure treesitterWithGrammars.dependencies) ++ [bloodGrammar];
in {
  inherit treesitterRuntime;
  treesitterParsers = nixpkgsParsers ++ ["blood"];

  plugins =
    pinned
    // {
      # Neovim 0.13 deprecated vim.F.if_nil. Drop this when Bufferline catches up.
      "bufferline.nvim" = pinned."bufferline.nvim".overrideAttrs {
        postPatch = ''
          substituteInPlace lua/bufferline/highlights.lua \
            --replace-fail 'vim.F.if_nil(' 'vim.nonnil('
        '';
      };
      # Drop this when nvim-lspconfig's ESLint hooks use vim.uri directly.
      "nvim-lspconfig" = pinned."nvim-lspconfig".overrideAttrs {
        postPatch = ''
          substituteInPlace lsp/eslint.lua \
            --replace-fail 'vim.uri_from_fname(' 'vim.uri.from_fname(' \
            --replace-fail 'vim.uri_from_bufnr(' 'vim.uri.from_buf('
        '';
      };
      # Native Rust matcher / library built by nixpkgs.
      "blink.cmp" = withoutDeps vimPlugins.blink-cmp;
      "codediff.nvim" = withoutDeps vimPlugins.codediff-nvim;
      "fff.nvim" = withoutDeps vimPlugins.fff-nvim;
      # Queries must match the nixpkgs-built grammars; textobjects tracks the
      # same main-branch API.
      "nvim-treesitter" = withoutDeps vimPlugins.nvim-treesitter;
      "nvim-treesitter-textobjects" = withoutDeps vimPlugins.nvim-treesitter-textobjects;
    };
}
