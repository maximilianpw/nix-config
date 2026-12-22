-- Monitor Configuration
-- =====================

local INTERNAL = "eDP-1"
-- BenQ RD280U on the desk, left of the laptop: 3840x2560 at 1.6x is
-- 2400x1600 logical, so the 1800x1200 panel sits at x=2400, bottom-aligned.
local DESK = "desc:BNQ BenQ RD280U"
local INTERNAL_POSITION = "2400x400"
local LID_STATE = "/proc/acpi/button/lid/LID0/state"

local function lid_closed()
	local file = io.open(LID_STATE, "r")
	if not file then
		return false
	end
	local state = file:read("a")
	file:close()
	return state:find("closed") ~= nil
end

local function external_connected()
	for _, monitor in ipairs(hl.get_monitors()) do
		if monitor.name ~= INTERNAL then
			return true
		end
	end
	return false
end

-- Framework 13 internal panel; off while docked with the lid shut. Evaluated
-- on every load so a reload in clamshell mode does not light the panel back up.
local function apply_internal()
	hl.monitor({
		output = INTERNAL,
		mode = "preferred",
		position = INTERNAL_POSITION,
		scale = "1.6",
		disabled = lid_closed() and external_connected(),
	})
end

apply_internal()

hl.monitor({
	output = DESK,
	mode = "preferred",
	position = "0x0",
	scale = "1.6",
})

-- External displays use auto scaling instead of inheriting 1.6x
hl.monitor({
	output = "",
	mode = "preferred",
	position = "auto",
	scale = "auto",
})

-- The panel defaults to workspace 2 at the desk. Start on 1 when undocked.
hl.on("hyprland.start", function()
	if not external_connected() then
		hl.dispatch(hl.dsp.focus({ workspace = 1 }))
	end
end)

hl.on("monitor.added", apply_internal)
hl.on("monitor.removed", apply_internal)

-- logind ignores the lid while docked and suspends otherwise; locking here
-- puts hyprlock up before the suspend starts instead of racing it.
hl.bind("switch:on:Lid Switch", function()
	if external_connected() then
		apply_internal()
	else
		hl.exec_cmd("loginctl lock-session")
	end
end, { locked = true, description = "Lid closed: lock, or turn the panel off when docked" })

hl.bind("switch:off:Lid Switch", apply_internal, { locked = true, description = "Lid opened: turn the panel back on" })

return { internal = INTERNAL, desk = DESK }
