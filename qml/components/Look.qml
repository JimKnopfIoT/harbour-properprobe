pragma Singleton
import QtQuick 2.6

QtObject {
    readonly property color green: "#28c76f"
    readonly property color orange: "#ff8a00"
    readonly property color blue: "#4db8ff"
    readonly property color violet: "#b58cff"
    readonly property color red: "#ff4d4d"
    readonly property color grey: "#6b6f7a"

    function state(s, present) {
        return s === "running" ? green : s === "lost" || s === "unplugged" ? red
             : s === "ready" || s === "busy" || present ? orange : grey
    }
    function tint(c, alpha) { return Qt.rgba(c.r, c.g, c.b, alpha) }
}
