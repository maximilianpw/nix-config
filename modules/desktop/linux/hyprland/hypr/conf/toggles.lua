-- Runtime toggles that survive reloads and logins. The config files are
-- read-only Nix store links, so state lives under $XDG_STATE_HOME instead.

local M = {}

local state_home = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")
local flags_file = state_home .. "/hyprland-toggles"
local layouts_file = state_home .. "/hyprland-workspace-layouts"

local flags = {
	transparent = function()
		hl.config({ decoration = { active_opacity = 0.9, inactive_opacity = 0.8 } })
	end,
}

local layout_cycle = { dwindle = "scrolling", scrolling = "master", master = "dwindle" }

local function read_lines(path)
	local lines = {}
	local file = io.open(path, "r")
	if not file then
		return lines
	end
	for line in file:lines() do
		table.insert(lines, line)
	end
	file:close()
	return lines
end

local function write_lines(path, lines)
	local file, err = io.open(path, "w")
	if not file then
		hl.notification.create({ text = "Could not save toggle: " .. err, icon = "error", duration = 5000 })
		return false
	end
	file:write(table.concat(lines, "\n"), #lines > 0 and "\n" or "")
	file:close()
	return true
end

local function enabled_flags()
	local enabled = {}
	for _, name in ipairs(read_lines(flags_file)) do
		if flags[name] then
			enabled[name] = true
		end
	end
	return enabled
end

local function saved_layouts()
	local layouts = {}
	for _, line in ipairs(read_lines(layouts_file)) do
		local workspace, layout = line:match("^(%d+)=(%a+)$")
		if workspace and layout_cycle[layout] then
			layouts[workspace] = layout
		end
	end
	return layouts
end

function M.flip(name)
	local enabled = enabled_flags()
	enabled[name] = not enabled[name] or nil

	local lines = {}
	for flag in pairs(enabled) do
		table.insert(lines, flag)
	end
	table.sort(lines)

	-- Turning a flag off has to restore the base config, which only a reload
	-- re-runs; reloading from inside this callback would close the Lua state
	-- it is running in, so hyprctl does it from outside.
	if write_lines(flags_file, lines) then
		hl.exec_cmd("hyprctl reload")
	end
end

function M.cycle_layout()
	local workspace = hl.get_active_workspace()
	if not workspace or workspace.special or workspace.id < 1 then
		return
	end

	local id = tostring(workspace.id)
	local next_layout = layout_cycle[workspace.tiled_layout] or "dwindle"
	hl.workspace_rule({ workspace = id, layout = next_layout })
	-- A runtime workspace rule refreshes window state but not layouts;
	-- re-setting general.layout is what makes Hyprland re-match algorithms.
	hl.config({ general = { layout = hl.get_config("general.layout") } })

	local layouts = saved_layouts()
	layouts[id] = next_layout
	local lines = {}
	for saved_id, layout in pairs(layouts) do
		table.insert(lines, saved_id .. "=" .. layout)
	end
	table.sort(lines)
	write_lines(layouts_file, lines)

	hl.notification.create({ text = "Workspace " .. id .. ": " .. next_layout, icon = "info", duration = 1500 })
end

function M.apply()
	for name in pairs(enabled_flags()) do
		flags[name]()
	end
	for workspace, layout in pairs(saved_layouts()) do
		hl.workspace_rule({ workspace = workspace, layout = layout })
	end
end

return M
