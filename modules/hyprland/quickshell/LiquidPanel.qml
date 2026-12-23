import QtQuick
import QtQuick.Shapes

Shape {
    id: liquid
    required property real progress
    required property bool dockedRight
    preferredRendererType: Shape.CurveRenderer

    function ramp(start, end) {
        const t = Math.max(0, Math.min(1, (progress - start) / (end - start)));
        return t * t * (3 - 2 * t);
    }

    // The lip widens before the drop reaches its full depth. One small overshoot
    // settles the lower edge without ever scaling the controls or their text.
    readonly property real spread: ramp(0, 0.53)
    readonly property real tension: 1 - ramp(0.23, 0.62)
    readonly property real overshoot: Math.min(height * 0.024, 10) * ramp(0.55, 0.77) * (1 - ramp(0.77, 1))
    readonly property real depth: height * ramp(0, 0.77) + overshoot
    readonly property real contentOpacity: ramp(0.54, 0.84)

    ShapePath {
        fillColor: Desktop.base
        strokeWidth: -1
        PathSvg {
            path: {
                const w = liquid.width, h = liquid.depth;
                if (w <= 0 || h <= 0) return "";
                const k = Desktop.cornerInset, t = liquid.tension;
                const middle = liquid.dockedRight ? w : w / 2;
                const reach = middle * (0.22 + 0.78 * liquid.spread);
                const left = middle - reach, right = middle + reach;
                const pinch = Math.min(reach * 0.27, h * 0.32) * t;
                const lip = Math.min(30 + 26 * t, h * 0.23);
                const radius = Math.min(38, h / 2, reach);
                const rx = radius + (reach - radius) * t;
                const ry = radius + (h * 0.52 - radius) * t;
                const bend = k + (0.45 - k) * t;
                const a = left + pinch, b = right - pinch;
                const side = (lip + h - ry) / 2;
                const start = `M${a-lip} 0
                    C${a-k*lip} 0 ${a} ${k*lip} ${a} ${lip}
                    C${a} ${side} ${left} ${side} ${left} ${h-ry}
                    C${left} ${h-bend*ry} ${left+bend*rx} ${h} ${left+rx} ${h}`;
                if (liquid.dockedRight) {
                    const join = Math.min(lip, (reach - rx) / 2);
                    return start + ` H${w-join} C${w-k*join} ${h} ${w} ${h+k*join} ${w} ${h+join} V0 Z`;
                }
                return start + ` H${right-rx}
                    C${right-bend*rx} ${h} ${right} ${h-bend*ry} ${right} ${h-ry}
                    C${right} ${side} ${b} ${side} ${b} ${lip}
                    C${b} ${k*lip} ${b+k*lip} 0 ${b+lip} 0 Z`;
            }
        }
    }
}
