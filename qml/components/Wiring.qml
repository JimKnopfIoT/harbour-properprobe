import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

// The pin headers of a JTAGulator above the 20-pin connector of an adapter,
// both seen from above with pin 1 at the upper right, and the wires to move.
Column {
    id: root
    property var pins: ({})     // channels as tdi, tdo, tck, tms, -1: unknown
    property bool swd: false    // then swclk and swdio
    property bool uart: false   // then txd and rxd
    property bool plug: true    // false: only the JTAGulator
    property int first: 0       // channels in use
    property int last: 23
    property bool husky: false
    property string level: ""
    readonly property var signalPins: !plug ? [] : uart ? [
        { name: "TXD", channel: pins.txd, pin: 2, color: "#28c76f" },
        { name: "RXD", channel: pins.rxd, pin: 3, color: "#4db8ff" }
    ] : swd ? [
        { name: "SWDIO", channel: pins.swdio, pin: 7, color: "#b58cff" },
        { name: "SWCLK", channel: pins.swclk, pin: 9, color: "#ff8a00" }
    ] : [
        { name: "TDI", channel: pins.tdi, pin: 5, color: "#4db8ff" },
        { name: "TMS", channel: pins.tms, pin: 7, color: "#b58cff" },
        { name: "TCK", channel: pins.tck, pin: 9, color: "#ff8a00" },
        { name: "TDO", channel: pins.tdo, pin: 13, color: "#28c76f" }
    ]
    spacing: Theme.paddingSmall
    onSignalPinsChanged: picture.requestPaint()
    onFirstChanged: picture.requestPaint()
    onLastChanged: picture.requestPaint()
    onHuskyChanged: picture.requestPaint()

    Canvas {
        id: picture
        readonly property real k: width / 756
        width: parent.width
        height: (root.plug ? (root.uart ? 300 : 340) : 152) * k
        onWidthChanged: requestPaint()
        onPaint: {
            if (k <= 0) return // a scale of 0 would spoil the context for good
            var c = getContext("2d")
            c.reset()
            c.clearRect(0, 0, width, height)
            c.scale(k, k)
            var pitch = 42, size = 38, boardY = 70, plugY = 262
            var grey = "#6b6f7a", dim = "#9a9ca5", ground = "#d5d7de", supply = "#ffd84d", red = "#ff4d4d"

            // Column 0 is at the right, row 0 at the top.
            function headerPlace(header, index) { // index: 0 GND, 1 VADJ, 2 to 9 channels 0 to 7
                var n = index - 2
                var top = index < 2 || (n > 0 && n % 2 === 0)
                var column = index < 2 ? index : top ? n / 2 + 1 : (n + 1) / 2 | 0
                return { x: 668 - header * 228 - column * pitch, y: boardY + (top ? 0 : pitch) }
            }
            function channelPlace(n) { return headerPlace(n / 8 | 0, n % 8 + 2) }
            function plugPlace(pin) {
                if (root.uart) return { x: 422 - (pin - 1) * pitch, y: plugY }
                return { x: 569 - ((pin - 1) / 2 | 0) * pitch, y: plugY + (pin % 2 ? 0 : pitch) }
            }
            function box(x, y, w, h, r, fill, line, thick) {
                c.beginPath(); c.roundedRect(x, y, w, h, r, r)
                c.fillStyle = fill; c.fill()
                if (line) { c.strokeStyle = line; c.lineWidth = thick || 1; c.stroke() }
            }
            function text(s, x, y, px, colour, bold, align) {
                c.font = (bold ? "bold " : "") + px + "px sans-serif"
                c.fillStyle = colour; c.textAlign = align || "center"; c.textBaseline = "middle"
                c.fillText(s, x, y)
            }
            function pin(p, name, label, mark, line) {
                box(p.x - size / 2, p.y - size / 2, size, size, 6, name ? mark : "#14151b", name ? mark : line || "rgba(107,111,122,0.6)", line ? 2 : 1)
                if (name) text(name, p.x, p.y - (label ? 7 : 0), name.length > 4 ? 11 : 14, "#101116", true)
                if (label) text(label, p.x, p.y + (name ? 9 : 0), name ? 11 : 13, name ? "#101116" : dim)
            }
            function forbidden(p, label) {
                box(p.x - size / 2, p.y - size / 2, size, size, 6, "rgba(255,77,77,0.15)", red)
                text("✕", p.x, p.y, 32, "rgba(255,77,77,0.45)")
                text(label, p.x, p.y, 12, dim)
            }
            function wire(from, to, mark) {
                // Pins in the row away from the wire are reached through the gap beside them.
                var x1 = from.x - (from.y < boardY + 1 ? pitch / 2 : 0), x2 = to.x - (to.y > plugY + 1 ? pitch / 2 : 0)
                var y1 = boardY + pitch + size / 2, y2 = plugY - size / 2
                c.beginPath(); c.moveTo(from.x, from.y); c.lineTo(x1, from.y); c.lineTo(x1, y1)
                c.bezierCurveTo(x1, y1 + 70, x2, y2 - 70, x2, y2)
                c.lineTo(x2, to.y); c.lineTo(to.x, to.y)
                c.strokeStyle = mark; c.lineWidth = 4; c.lineCap = "round"; c.lineJoin = "round"; c.stroke()
            }

            box(1, 1, 740, 148, 16, "rgba(181,140,255,0.07)", "rgba(181,140,255,0.6)", 2)
            text("JTAGulator", 14, 22, 18, "#b58cff", true, "left")
            box(711, 58, 38, 34, 4, "#2a2c36", grey)
            text("USB", 730, 75, 13, dim)
            var i, s
            if (root.plug && root.uart) {
                box(plugPlace(3).x - 26, plugY - 26, 2 * pitch + 52, 52, 6, "#1b1c24", grey, 2)
            } else if (root.plug) { // the connector with its key
                var left = plugPlace(19).x - 32, wide = 9 * pitch + 64
                box(left, plugY - 30, wide, pitch + 60, 6, "#1b1c24", grey, 2)
                c.fillStyle = grey; c.fillRect(left + wide / 2 - 21, plugY - 30, 42, 7)
            }
            for (i = 0; i < root.signalPins.length; ++i) {
                s = root.signalPins[i]
                if (s.channel >= 0) wire(channelPlace(s.channel), plugPlace(s.pin), s.color)
            }
            if (root.plug) wire(headerPlace(0, 0), plugPlace(root.uart ? 1 : 4), ground)

            function find(key, value) {
                for (var j = 0; j < root.signalPins.length; ++j)
                    if (root.signalPins[j][key] === value) return root.signalPins[j]
                return null
            }
            for (i = 0; i < 24; ++i) {
                s = find("channel", i)
                var used = s || (i >= root.first && i <= root.last)
                c.globalAlpha = used ? 1 : 0.35
                pin(channelPlace(i), s ? s.name : "", "CH" + i, s ? s.color : "", !root.plug && used ? "#4db8ff" : "")
                c.globalAlpha = 1
            }
            for (i = 0; i < 3; ++i) {
                var named = i === 0 || !root.plug
                pin(headerPlace(i, 0), named ? "GND" : "", named ? "" : "GND", ground)
                forbidden(headerPlace(i, 1), "VADJ")
            }
            if (root.plug && root.uart) {
                var names = ["GND", "RX", "TX"]
                for (i = 0; i < 3; ++i) {
                    s = find("pin", i + 1)
                    pin(plugPlace(i + 1), names[i], "", !s ? ground : s.channel >= 0 ? s.color : grey)
                }
            } else if (root.plug) {
                for (i = 1; i <= 20; ++i) {
                    s = find("pin", i)
                    if (root.husky && i < 3) forbidden(plugPlace(i), "3.3 V")
                    else pin(plugPlace(i), s ? s.name : i === 4 ? "GND" : i === 1 ? "VTref" : "", "" + i,
                             s ? (s.channel >= 0 ? s.color : grey) : i === 4 ? ground : supply)
                }
                if (!root.husky) { c.fillStyle = supply; c.fillRect(plugPlace(1).x + size / 2, plugY - 2, 44, 3.5) }
            }
        }
    }
    Label {
        visible: root.plug
        width: parent.width
        text: root.uart ? qsTr("USB-UART-Adapter") : root.swd ? "J-Link / ST-Link" : root.husky ? "ChipWhisperer Husky" : "Olimex / J-Link"
        font { pixelSize: Theme.fontSizeSmall; bold: true }
    }
    Repeater { // the same as text, because the picture is small on a phone
        model: root.signalPins
        Label {
            width: root.width
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            font.pixelSize: Theme.fontSizeSmall
            text: "<font color='" + modelData.color + "'><b>" + modelData.name + "</b></font>  "
                  + (modelData.channel >= 0 ? "CH" + modelData.channel : "?") + "  →  "
                  + (root.uart ? (modelData.name === "TXD" ? "RX" : "TX") : qsTr("Stift %1").arg(modelData.pin))
        }
    }
    Label {
        visible: root.plug
        width: root.width
        wrapMode: Text.Wrap
        textFormat: Text.StyledText
        font.pixelSize: Theme.fontSizeSmall
        text: "<b>GND</b>  →  " + (root.uart ? "GND" : qsTr("Stift %1").arg(4))
              + (root.uart ? "" : "<br><font color='" + (root.husky ? "#ff4d4d" : "#ffd84d") + "'><b>" + (root.husky ? "3.3 V" : "VTref") + "</b></font>  "
              + (root.husky ? qsTr("frei lassen, liefert selbst 3,3 V") : qsTr("Stift 1, vom Board, %1 V").arg(root.level)))
    }
}
