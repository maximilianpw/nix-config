local status = require("./status.luau")
noctalia.setUpdateInterval(60000)
barWidget.setGlyph("coffee")
barWidget.setVisible(false)

update = status({ "desktop-toggle", "idle", "status" }, function(state)
	barWidget.setVisible(state == "awake")
end)
onIpc = update
