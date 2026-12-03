# Editor-only tools Neovim invokes directly (language servers, debuggers,
# linters). Shared by the Home Manager editor and the Nixvim packages so both
# resolve the same binaries. Formatters live in
# modules/packages/dev-tools.nix so terminals and VCS hooks can use them too.
pkgs:
with pkgs;
  lib.optionals stdenv.hostPlatform.isLinux [
    # C compiler is required by nvim-treesitter parser builds (`tree-sitter build` invokes `cc`).
    # Keep this Linux-only; on macOS, prefer Apple's toolchain.
    stdenv.cc
  ]
  ++ [
    tree-sitter # Parser generator tool
    astro-language-server
    bash-language-server
    vscode-langservers-extracted # cssls, html, jsonls, eslint
    dockerfile-language-server
    lua-language-server
    nil # Nix LSP
    # TypeScript 7 (native): `tsc`, and the TS/JS language server (`tsc --lsp`).
    typescript-go
    tailwindcss-language-server
    rust-analyzer
    # taplo (TOML LSP + formatter) comes from dev-tools.nix.
    yaml-language-server
    hadolint # Dockerfile linter
    shellcheck # bash-language-server runs it for diagnostics
    tflint # Terraform linter
    vale # Prose linter
  ]
