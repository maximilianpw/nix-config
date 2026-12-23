; extends

; Upstream captures these with Zed names that Neovim has no highlight group for.
(self) @variable.builtin

(variant
  name: [
    (identifier)
    (raw_identifier)
  ] @constructor)
