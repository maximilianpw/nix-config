-- Editor actions driven end to end, run inside the terminal package by
-- tests/run.sh: the real TypeScript server, a real terminal float and the
-- packaged Lazygit hook calling back over RPC.
local registry = require("config.plugins")

local dir = vim.fs.joinpath(vim.fn.stdpath("state"), "actions")
vim.fn.mkdir(vim.fs.joinpath(dir, ".git"), "p")
local function write(name, lines)
  local path = vim.fs.joinpath(dir, name)
  vim.fn.writefile(lines, path)
  return path
end
local function press(keys)
  vim.api.nvim_feedkeys(vim.keycode(keys), "xt", false)
end
local function current_file()
  return vim.fs.basename(vim.api.nvim_buf_get_name(0))
end

-- The sandbox has no clipboard, so stand one in before the first use.
local clipboard = { {}, "v" }
local function copy(lines, regtype)
  clipboard = { lines, regtype }
end
local function paste()
  return clipboard
end
vim.g.clipboard = { name = "test", copy = { ["+"] = copy, ["*"] = copy }, paste = { ["+"] = paste, ["*"] = paste } }
vim.g.loaded_clipboard_provider = nil
vim.cmd.runtime("autoload/provider/clipboard.vim")

-- <leader>yc: location, then a fence longer than any backticks in the lines.
vim.cmd.cd(dir)
vim.cmd.edit(write("notes.md", { "intro", "```ts", "let x", "```" }))
press("ggjVG<leader>yc<Esc>")
local copied = vim.fn.getreg("+")
assert(copied == "notes.md:2-4\n````md\n```ts\nlet x\n```\n````\n", "<leader>yc copied:\n" .. copied)
press("gg<leader>yc")
assert(
  vim.fn.getreg("+") == "notes.md:1\n```md\nintro\n```\n",
  "<leader>yc on one line copied:\n" .. vim.fn.getreg("+")
)

-- TypeScript: gd reaches the implementation, gD the .d.ts.
registry.trigger("nvim-lspconfig")
write("greet.js", { "// implementation", "export function greet(name) {", "  return name;", "}" })
write("greet.d.ts", { "export declare function greet(name: string): string;" })
write("tsconfig.json", { '{"compilerOptions":{"module":"nodenext"},"files":["main.ts"]}' })
vim.cmd.edit(write("main.ts", { 'import { greet } from "./greet.js";', "", 'greet("x");' }))
for _, case in ipairs({ { "gd", "greet.js", 2 }, { "gD", "greet.d.ts", 1 } }) do
  local key, file, line = unpack(case)
  vim.cmd.edit("main.ts")
  -- Editing the current file again detaches its servers for a moment.
  assert(
    vim.wait(20000, function()
      return #vim.lsp.get_clients({ bufnr = 0, name = "tsc" }) > 0
    end, 50),
    "tsc did not attach"
  )
  vim.api.nvim_win_set_cursor(0, { 3, 1 })
  press(key)
  vim.wait(20000, function()
    return current_file() == file
  end, 50)
  assert(current_file() == file, key .. " opened " .. current_file())
  assert(vim.api.nvim_win_get_cursor(0)[1] == line, key .. " missed the function")
end

-- Lazygit's edit hook: close the float, then open the file in the window
-- Lazygit was opened from, whichever that was.
local target = write("it's a target.txt", { "one", "two", "three" })
vim.cmd("silent! only")
vim.cmd.vsplit(write("right.txt", { "right" }))
for _, side in ipairs({ "h", "l" }) do
  vim.cmd.wincmd(side)
  local origin = vim.api.nvim_get_current_win()
  -- Like Lazygit, it quits when it receives a key.
  require("snacks").terminal.open({ "bash", "-c", "read -rsn1" })
  assert(vim.bo.buftype == "terminal", "the terminal float did not take focus")
  local terminal = vim.api.nvim_get_current_buf()
  local result
  vim.system({ vim.g.maxpw_lazygit_nvim_edit, "--line", "3", "--", target }, {
    env = { NVIM = vim.v.servername, PATH = vim.fs.dirname(vim.env.NVIM_TERMINAL) .. ":" .. vim.env.PATH },
  }, function(done)
    result = done
  end)
  vim.wait(20000, function()
    return result ~= nil and current_file() == "it's a target.txt"
  end, 50)
  assert(result and result.code == 0, "the hook failed: " .. vim.inspect(result))
  assert(current_file() == "it's a target.txt", "the hook opened " .. current_file())
  assert(vim.api.nvim_get_current_win() == origin, "the file opened outside the window Lazygit was opened from")
  assert(vim.api.nvim_win_get_cursor(0)[1] == 3, "the hook ignored the line")
  assert(#vim.api.nvim_list_tabpages() == 1, "the hook opened a tab")
  assert(#vim.fn.win_findbuf(terminal) == 0, "the terminal float stayed open")
  assert(
    vim.wait(20000, function()
      return not vim.api.nvim_buf_is_valid(terminal)
    end, 50),
    "the program in the float did not quit"
  )
  vim.cmd.edit("notes.md")
end

print("actions passed")
