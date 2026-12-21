import QtQuick

Text {
    property bool mono: false
    property bool glyph: false
    font.family: mono || glyph ? "JetBrainsMono Nerd Font" : "IBM Plex Sans"
    font.pixelSize: glyph ? 18 : mono ? 11 : 14
    font.weight: Font.Medium
    color: mono ? Desktop.muted : Desktop.text
    textFormat: Text.PlainText
    elide: Text.ElideRight
    verticalAlignment: Text.AlignVCenter
}
