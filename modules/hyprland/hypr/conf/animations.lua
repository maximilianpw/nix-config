-- Animations and Visual Effects
-- =============================

hl.config({
	animations = {
		enabled = true,
		workspace_wraparound = false,
	},

	decoration = {
		rounding = 17,
		rounding_power = 3.2,
		active_opacity = 1.0,
		inactive_opacity = 0.95,

		dim_inactive = true,
		dim_strength = 0.15,

		blur = {
			enabled = true,
			size = 8,
			passes = 3,
			ignore_opacity = true,
		},

		-- The default shadow (#1a1a1a) is lighter than the desktop frame, so it
		-- reads as a grey halo around windows.
		shadow = { enabled = false },

		glow = {
			enabled = true,
			range = 10,
			-- Hyprland dims the glow around rounded corners; a steeper falloff than 1
			-- makes it look cut off there.
			render_power = 1,
			color = "rgba(d3d6e039)",
			color_inactive = "rgba(ffffff00)",
		},
	},
})

hl.curve("ease", { type = "bezier", points = { { 0.20, 0.10 }, { 0.10, 1.00 } } })

hl.animation({ leaf = "windows", enabled = true, speed = 2, bezier = "ease", style = "popin" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "ease", style = "slide" })
hl.animation({ leaf = "border", enabled = true, speed = 3, bezier = "ease" })
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "ease" })
hl.animation({ leaf = "workspaces", enabled = false })
