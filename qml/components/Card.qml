import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

Rectangle {
    property color accent: Look.green
    radius: Theme.paddingLarge
    color: Qt.rgba(1, 1, 1, 0.04)
    border.width: 1
    border.color: Look.tint(accent, 0.5)
}
