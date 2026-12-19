-- wf-recorder captures through Wayland, outside the PipeWire privacy widget.
barWidget.setVisible(false)
barWidget.setColor("error")
barWidget.setText("● REC")
barWidget.setTooltip("Stop recording")

local function refresh()
	noctalia.runAsync({ "systemctl", "--user", "--quiet", "is-active", "screen-record.service" }, function(result)
		barWidget.setVisible(result.exitCode == 0)
	end)
end

function onIpc(event)
	if event == "refresh" then
		refresh()
	end
end

refresh()
