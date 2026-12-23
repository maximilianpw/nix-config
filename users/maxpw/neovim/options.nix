# Declarative editor options, applied by Nixvim before lua/config runs.
# Behavior that is not a plain assignment stays in lua/config/options.lua.
{
  luaLoader.enable = true;

  filetype.extension.blood = "blood";

  globals = {
    # Must be set before any mapping is defined.
    mapleader = " ";
    maplocalleader = " ";
    have_nerd_font = true;
  };

  opts = {
    number = true;
    relativenumber = true;
    mouse = "a";
    showmode = false;

    breakindent = true;
    undofile = true;
    ignorecase = true;
    smartcase = true;

    signcolumn = "yes";
    updatetime = 250;
    timeoutlen = 300;
    splitright = true;
    splitbelow = true;
    list = true;
    inccommand = "split";
    cursorline = true;
    scrolloff = 10;
    confirm = true;

    tabstop = 2;
    shiftwidth = 2;
    expandtab = true;
    listchars = {
      tab = "» ";
      trail = "·";
      nbsp = "␣";
    };

    termguicolors = true;

    # Floats are framed by background colour, not lines: catppuccin's
    # float.solid paints this space border in the float's own colour. Not
    # "none": Snacks and neo-tree treat it as unset and draw lines instead.
    winborder = "solid";

    completeopt = "menu,menuone,noselect";
    pumheight = 15;

    virtualedit = "block";
    fillchars = {
      fold = "⸱";
      foldopen = "▾";
      foldclose = "▸";
      foldsep = " ";
      diff = "╱";
      eob = " ";
    };
    smoothscroll = true;
    foldlevel = 99;
    foldmethod = "expr";
    foldexpr = "v:lua.vim.treesitter.foldexpr()";
    foldtext = "";

    wildmode = "longest:full,full";
    wildignore = ["*.o" "*.obj" ".git" "node_modules" "*.pyc"];
  };
}
