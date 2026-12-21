import QtQuick
import QtQuick.Shapes

Item {
    id: surface
    property color color: Desktop.card
    property color outline: "transparent"
    property real radius: 24
    property bool flushTop: false
    property bool flushRight: false
    // Paint just the outside corners over a rectangular image.
    property bool inverted: false

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: surface.color
            strokeColor: surface.outline
            strokeWidth: 1.5
            fillRule: ShapePath.OddEvenFill
            PathSvg {
                path: {
                    const w = surface.width, h = surface.height;
                    if (w <= 0 || h <= 0) return "";
                    const r = Math.min(surface.radius, w / 2, h / 2);
                    const t = surface.flushTop ? 0 : r, b = surface.flushRight ? 0 : r;
                    const k = Desktop.cornerInset;
                    return (surface.inverted ? `M0 0 H${w} V${h} H0 Z ` : "")
                        + `M${t} 0 H${w-t} C${w-k*t} 0 ${w} ${k*t} ${w} ${t}
                           V${h-b} C${w} ${h-k*b} ${w-k*b} ${h} ${w-b} ${h}
                           H${r} C${k*r} ${h} 0 ${h-k*r} 0 ${h-r}
                           V${t} C0 ${k*t} ${k*t} 0 ${t} 0 Z`;
                }
            }
        }
    }
}
