{pkgs, ...}: {
  home.packages = with pkgs; [
    # Nerd/symbols (terminal, waybar, icons)
    nerd-fonts.jetbrains-mono
    nerd-fonts.fira-code
    maple-mono.NF
    nerd-fonts.symbols-only

    # OpenMono, Kinky and Nerd desktop families
    openmono
    openmono-nerd

    # Non-nerd system stacks & coverage
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    liberation_ttf
    dejavu_fonts
    unifont

    ibm-plex
    roboto
    roboto-mono
    ubuntu-classic
    cantarell-fonts
  ];

  fonts.fontconfig = {
    enable = true;

    defaultFonts = {
      monospace = [
        "JetBrainsMono Nerd Font"
        "FiraCode Nerd Font"
        "Noto Sans Mono" # non-nerd fallback
        "Symbols Nerd Font" # icons/glyphs fallback
        "Noto Color Emoji"
      ];
      sansSerif = [
        "Noto Sans"
        "Liberation Sans"
        "DejaVu Sans"
        "Noto Sans CJK SC" # or JP/KR/TC as needed
        "Noto Color Emoji"
      ];
      serif = [
        "Noto Serif"
        "Liberation Serif"
        "DejaVu Serif"
        "Noto Color Emoji"
      ];
    };
  };
}
