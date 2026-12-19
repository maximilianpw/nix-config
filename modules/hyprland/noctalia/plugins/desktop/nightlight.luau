local status = require("./status.luau")
noctalia.setUpdateInterval(60000)
barWidget.setGlyph("moon")
barWidget.setVisible(false)

update = status({ "desktop-toggle", "nightlight", "status" }, function(state)
	barWidget.setVisible(state == "on")
end)
onIpc = update
