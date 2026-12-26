local panes = require("panes")

-- These programs handle ctrl+hjkl themselves; Neovim hands focus back to Rex
-- at its own edges (users/maxpw/neovim/config/lua/plugins/editor/vim-tmux-navigator.lua).
local passthrough = {
  vi = true,
  vim = true,
  nvim = true,
  view = true,
  vimdiff = true,
  nvimdiff = true,
  fzf = true,
}

local function foreground_handles_navigation(ctx)
  local fg = panes.foreground(ctx.block_id)
  if not fg then
    return false
  end
  for _, name in ipairs({ fg.name or "", (fg.argv0 or ""):match("[^/]*$") or "" }) do
    if passthrough[name:lower()] then
      return true
    end
  end
  return false
end

-- Rex 1.0 dropped the app's pane.focus_recent.in_tab; the server's focus
-- history does the same, and called again it steps back to where it came
-- from, so the key toggles between the tab's two most recent panes.
rex.action({
  name = "focus_recent_pane",
  title = "Switch to Last Pane",
  keywords = "previous recent toggle focus",
  run = function(ctx)
    local described = ctx.block_id and rex.session.describe_block({ block_id = ctx.block_id })
    local window_id = described and described.block.window_id
    if window_id ~= nil then
      rex.call("focus_history.reverse", { window_id = window_id })
    end
  end,
})

-- Rune has no native pane.move_to_new_tab. A new window must start a
-- program, so move the live pane beside a short-lived placeholder. Close
-- only that block, even if the move failed or the focus changed.
rex.action({
  name = "move_pane_to_new_tab",
  title = "Move Pane to New Tab",
  run = function(ctx)
    if not ctx.block_id then
      error("focus a pane first", 0)
    end
    local window, err = rex.session.new_window({
      focus = false,
      layout = panes.shell_block(nil, { command = { "sleep", "30" }, shell = "none" }),
    })
    if not window then
      error(err, 0)
    end
    local anchor = window.block_ids[1]
    local _, move_err = rex.session.move_block({ block_id = ctx.block_id, anchor_block_id = anchor })
    local _, close_err = rex.call("block.close", { session_id = ctx.session_id, block_id = anchor })
    if move_err or close_err then
      error(move_err or close_err, 0)
    end
  end,
})

local directions = { h = "left", j = "down", k = "up", l = "right" }

for key, direction in pairs(directions) do
  -- Returning false at a layout edge lets the key reach the terminal, so
  -- ctrl+l still clears a shell that has no pane to its right.
  rex.bind("ctrl+" .. key, function(ctx)
    if foreground_handles_navigation(ctx) then
      return false
    end
    local before = rex.session.view({})
    local after = rex.session.focus_direction({ direction = direction })
    return before ~= nil and after ~= nil and after.revision ~= before.revision
  end)
end

rex.mode("resize", { exclusive = true })
rex.bind("cmd+alt+r", "client.mode.enter", { name = "resize" })

local resize_keys = { left = "left", down = "down", up = "up", right = "right" }
for key, direction in pairs(directions) do
  resize_keys[key] = direction
end
for key, direction in pairs(resize_keys) do
  rex.bind("resize/" .. key, "pane.resize", { direction = direction })
  rex.bind("resize/shift+" .. key, "pane.resize", { direction = direction, amount = 15 })
end
rex.bind("resize/=", "pane.balance")
rex.bind("resize/enter", "client.mode.exit")

require("popups")
require("projects")
require("runs")
require("kim")
require("vev")
-- pi 1.7.0+ reports `pi --session <uuid>` over OSC 7577 so a Rex restart can
-- resume it; Rex 1.0 ships no pi rule. Without `flags` the rule trusts
-- only that exact command, so a pi started with restriction flags (-t, -e,
-- --no-skills, ...) or a custom --session-dir is not resumed.
rex.set("resume.trust.pi", { command = { "pi", "--session", rex.match.uuid } })
require("theme")

-- cmd+g replaces the app's default Find Next shortcut.
rex.bind("cmd+g", "lazygit_float")
rex.bind("ctrl+cmd+d", "lazydocker_float")
rex.bind("cmd+o", "project_open")
rex.bind("cmd+e", "run_split")
rex.bind("cmd+j", "workspace_open")
rex.bind("cmd+u", "agents_fanout")
rex.bind("cmd+b", "pane.move_to_new_tab")
rex.bind("cmd+i", "kim_session")
rex.bind("ctrl+space", "focus_recent_pane")

-- Only the Linux desktop has this file (files/managed-linux-desktop). It comes
-- last, because it reads the keys bound above.
local linux_desktop = io.open(os.getenv("HOME") .. "/.config/rex/linux_desktop.lua")
if linux_desktop then
  linux_desktop:close()
  require("linux_desktop")
end
