-- Input Configuration
-- ===================

hl.config({
	input = {
		kb_layout = "us",
		kb_variant = "colemak_dh",
		kb_options = "compose:ralt",
		repeat_rate = 50,
		repeat_delay = 300,
		resolve_binds_by_sym = true,
		focus_on_close = 2,
		touchpad = {
			natural_scroll = false,
			scroll_factor = 0.35,
			drag_lock = 1,
			middle_button_emulation = true,
			clickfinger_behavior = true,
		},
		accel_profile = "flat",
		sensitivity = 0,
	},

	-- Layout and Window Management
	-- ============================

	general = {
		gaps_in = 4,
		gaps_out = 6,
		float_gaps = 0,
		border_size = 2,
		resize_on_border = true,
		allow_tearing = false,
		layout = "dwindle",

		-- Solid white active border (was Hyprland's default blue gradient).
		col = {
			active_border = {colors = {"rgba(ffffffff)"}},
			inactive_border = "rgba(595959aa)",
		},

		snap = {
			enabled = true,
			window_gap = 10,
			monitor_gap = 10,
			border_overlap = true,
		},
	},

	dwindle = {
		smart_split = true,
		preserve_split = true,
	},

	master = {
		mfact = 0.65,
		new_status = "slave",
		new_on_active = "after",
		orientation = "left",
	},

	-- Miscellaneous Settings
	-- ======================

	cursor = {
		no_hardware_cursors = 2,
		no_break_fs_vrr = 2,
		inactive_timeout = 3,
		hide_on_key_press = true,
	},

	misc = {
		disable_hyprland_logo = true,
		focus_on_activate = true,
		mouse_move_enables_dpms = false,
		key_press_enables_dpms = true,
		vrr = 2,
		enable_swallow = true,
		swallow_regex = "^(com\\.mitchellh\\.ghostty)$",
		swallow_exception_regex = "^(wev|nmtui)$",
		allow_session_lock_restore = true,
	},

	binds = {
		workspace_back_and_forth = false,
		allow_workspace_cycles = true,
	},

	group = {
		auto_group = false,
		groupbar = {
			enabled = true,
			gradients = true,
			render_titles = true,
		},
	},

	xwayland = {
		force_zero_scaling = true,
	},

	render = {
		direct_scanout = 2,
		-- Hyprland 0.57 auto-switches the output to HDR when a colour-managed
		-- (Chromium/Electron) window goes fullscreen; the modeset blanks the
		-- screen. Upstream made this opt-in in hyprwm/Hyprland#16976.
		cm_auto_hdr = 0,
	},
})

hl.gesture({
	fingers = 3,
	direction = "horizontal",
	action = "workspace",
})

-- An empty workspace_name is the unnamed special workspace SUPER+Y uses.
hl.gesture({ fingers = 3, direction = "up", action = "special" })

-- Four fingers carry the active window along, matching the 3-finger swipe's
-- direction; "r" includes empty workspaces so a window can move to a new one.
hl.gesture({
	fingers = 4,
	direction = "left",
	action = function()
		hl.dispatch(hl.dsp.window.move({ workspace = "r+1" }))
	end,
})
hl.gesture({
	fingers = 4,
	direction = "right",
	action = function()
		hl.dispatch(hl.dsp.window.move({ workspace = "r-1" }))
	end,
})
hl.gesture({ fingers = 4, direction = "down", action = "fullscreen" })
