import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

MouseArea {
    id: root
    property string text
    property color accent: Look.green
    property bool active: false

    width: Math.max(Theme.itemSizeSmall, label.implicitWidth + 2 * Theme.paddingLarge)
    height: Theme.itemSizeExtraSmall
    opacity: enabled ? 1 : 0.4

    Rectangle {
        anchors { fill: parent; topMargin: Theme.paddingSmall; bottomMargin: Theme.paddingSmall }
        radius: height / 2
        color: Look.tint(root.accent, root.pressed ? 0.4 : root.active ? 0.3 : 0.1)
        border.width: 1
        border.color: Look.tint(root.accent, root.active ? 1 : 0.6)
    }
    Label {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.accent
        font.pixelSize: Theme.fontSizeExtraSmall
        font.bold: true
    }
}
