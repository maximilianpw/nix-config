import QtQuick
import QtQuick.Shapes

Shape {
    id: ring
    property real thickness: 2
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: "transparent"; strokeColor: Desktop.track; strokeWidth: ring.thickness
        PathAngleArc {
            centerX: ring.width / 2; centerY: ring.height / 2
            radiusX: (ring.width - ring.thickness) / 2; radiusY: radiusX
            startAngle: -90; sweepAngle: 360
        }
    }
    ShapePath {
        fillColor: "transparent"; strokeColor: Desktop.accent; strokeWidth: ring.thickness; capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: ring.width / 2; centerY: ring.height / 2
            radiusX: (ring.width - ring.thickness) / 2; radiusY: radiusX
            startAngle: -90; sweepAngle: 360 * (TimeTools.stopwatch ? TimeTools.fraction : 1 - TimeTools.fraction)
        }
    }
}
