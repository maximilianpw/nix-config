import QtQuick
import QtQuick.Shapes

Item {
    id: surface
    property color color: Desktop.card
    property color outline: "transparent"
    property real radius: 24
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
                    const k = Desktop.cornerInset;
                    return (surface.inverted ? `M0 0 H${w} V${h} H0 Z ` : "")
                        + `M${r} 0 H${w-r} C${w-k*r} 0 ${w} ${k*r} ${w} ${r}
                           V${h-r} C${w} ${h-k*r} ${w-k*r} ${h} ${w-r} ${h}
                           H${r} C${k*r} ${h} 0 ${h-k*r} 0 ${h-r}
                           V${r} C0 ${k*r} ${k*r} 0 ${r} 0 Z`;
                }
            }
        }
    }
}
