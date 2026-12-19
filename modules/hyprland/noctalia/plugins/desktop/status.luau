-- Reuse the status JSON that also drives Waybar. IPC covers local clicks and
-- keybindings; the timer catches external changes and scheduled transitions.
return function(command, render)
	return function()
		noctalia.runAsync(command, function(result)
			local status = noctalia.json.decode(result.stdout)
			barWidget.setTooltip(if status then status.tooltip else nil)
			render(if status then status.class else "unavailable")
		end)
	end
end
