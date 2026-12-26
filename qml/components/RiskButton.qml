import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

// Filled red with a warning sign: this changes the connected device.
MouseArea {
    id: root
    property string text
    width: Math.min(label.implicitWidth + 2 * Theme.paddingLarge, parent ? parent.width : 9999)
    height: Theme.itemSizeExtraSmall
    opacity: enabled ? 1 : 0.35
    Rectangle {
        anchors { fill: parent; topMargin: Theme.paddingSmall; bottomMargin: Theme.paddingSmall }
        radius: height / 2
        color: root.pressed ? Qt.darker(Look.red, 1.4) : Look.red
    }
    Label {
        id: label
        anchors.centerIn: parent
        width: Math.min(implicitWidth, root.width - Theme.paddingLarge)
        truncationMode: TruncationMode.Fade
        text: "⚠  " + root.text
        color: "#1b0506"
        font { pixelSize: Theme.fontSizeExtraSmall; bold: true }
    }
}
