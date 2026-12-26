import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

// "I understand" before anything that changes a device.
BackgroundItem {
    id: root
    property string text
    property bool checked: false
    property bool automaticCheck: true
    width: parent.width
    height: Math.max(Theme.itemSizeSmall, label.height + 2 * Theme.paddingMedium)
    opacity: enabled ? 1 : 0.4
    onClicked: if (automaticCheck) checked = !checked
    Rectangle {
        id: box
        anchors { left: parent.left; leftMargin: Theme.paddingSmall; verticalCenter: parent.verticalCenter }
        width: Theme.iconSizeSmall; height: width; radius: Theme.paddingSmall
        color: root.checked ? Look.tint(Look.red, 0.3) : "transparent"
        border { width: 2; color: Look.red }
        Label { anchors.centerIn: parent; visible: root.checked; text: "✓"; color: Look.red; font { pixelSize: Theme.fontSizeSmall; bold: true } }
    }
    Label {
        id: label
        anchors { left: box.right; leftMargin: Theme.paddingMedium; right: parent.right; verticalCenter: parent.verticalCenter }
        text: root.text
        wrapMode: Text.Wrap
        font.pixelSize: Theme.fontSizeSmall
    }
}
