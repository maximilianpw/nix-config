-- Basic keymaps (non-plugin)

-- Clear highlights on search when pressing <Esc> in normal mode
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")

-- vim.snippet sessions survive <Esc>, and a stale session would keep <Tab>
-- jumping back into the snippet instead of indenting.
vim.keymap.set({ "i", "s" }, "<Esc>", function()
  if vim.snippet.active() then
    vim.snippet.stop()
  end
  return "<Esc>"
end, { expr = true, desc = "Escape and end snippet" })

-- Native multicursors: the default <C-l> clears them, but <C-l> is tmux
-- navigation here. Clearing the namespace is the documented alternative.
vim.keymap.set("n", "<C-q>", function()
  vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace("nvim.multicursor"), 0, -1)
end, { desc = "Clear multicursors" })

-- Neovim's grr/grn/gra/... LSP defaults would make the `gr` references picker
-- wait for 'timeoutlen'; their actions live under <leader>c and g instead.
for _, mode in ipairs({ "n", "x" }) do
  for _, map in ipairs(vim.api.nvim_get_keymap(mode)) do
    if map.lhs:match("^gr.") then
      vim.keymap.del(mode, map.lhs)
    end
  end
end

vim.keymap.set("n", "<leader>uu", function()
  vim.cmd.packadd("nvim.undotree")
  vim.cmd.Undotree()
end, { desc = "Undo Tree" })

-- Exit terminal mode
vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

-- The current line, or the lines a visual selection touches, as "path:3" or
-- "path:3-10".
local function selected_lines()
  local first, last = vim.fn.line("."), vim.fn.line(".")
  local location = string.format("%s:%d", vim.fn.expand("%:."), first)
  if vim.fn.mode():match("[vV\22]") then
    first, last = vim.fn.line("v"), vim.fn.line(".")
    if first > last then
      first, last = last, first
    end
    location = string.format("%s:%d-%d", vim.fn.expand("%:."), first, last)
  end
  return location, first, last
end

-- Copy file path with line number/range
vim.keymap.set({ "n", "v" }, "<leader>yd", function()
  local location = selected_lines()
  vim.fn.setreg("+", location)
  vim.notify("Copied: " .. location, vim.log.levels.INFO)
end, { desc = "Copy file path with line number/range" })

-- The same location above the lines themselves, for pasting into an agent or
-- an issue.
vim.keymap.set({ "n", "v" }, "<leader>yc", function()
  local location, first, last = selected_lines()
  local lines = vim.api.nvim_buf_get_lines(0, first - 1, last, false)
  local code = table.concat(lines, "\n")

  -- Longer than any run of backticks inside, so quoted Markdown stays intact.
  local fence = "```"
  for run in code:gmatch("`+") do
    if #run >= #fence then
      fence = run .. "`"
    end
  end
  local extension = vim.fn.expand("%:e")
  local language = extension ~= "" and extension or vim.bo.filetype

  vim.fn.setreg("+", table.concat({ location, fence .. language, code, fence }, "\n") .. "\n")
  vim.notify("Copied as code block: " .. location, vim.log.levels.INFO)
end, { desc = "Copy lines as Markdown code block" })

-- Better buffer navigation
vim.keymap.set("n", "<leader>bf", "<cmd>bfirst<cr>", { desc = "First buffer" })
vim.keymap.set("n", "<leader>bL", "<cmd>blast<cr>", { desc = "Last buffer" })

-- Quickfix navigation
vim.keymap.set("n", "[q", "<cmd>cprevious<cr>", { desc = "Previous quickfix" })
vim.keymap.set("n", "]q", "<cmd>cnext<cr>", { desc = "Next quickfix" })
vim.keymap.set("n", "[Q", "<cmd>cfirst<cr>", { desc = "First quickfix" })
vim.keymap.set("n", "]Q", "<cmd>clast<cr>", { desc = "Last quickfix" })

-- Better visual indentation (stay in visual mode)
vim.keymap.set("v", "<", "<gv", { desc = "Indent left and reselect" })
vim.keymap.set("v", ">", ">gv", { desc = "Indent right and reselect" })

-- Window resize with arrows
vim.keymap.set("n", "<C-Up>", "<cmd>resize +2<cr>", { desc = "Increase window height" })
vim.keymap.set("n", "<C-Down>", "<cmd>resize -2<cr>", { desc = "Decrease window height" })
vim.keymap.set("n", "<C-Left>", "<cmd>vertical resize -2<cr>", { desc = "Decrease window width" })
vim.keymap.set("n", "<C-Right>", "<cmd>vertical resize +2<cr>", { desc = "Increase window width" })
