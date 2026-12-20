import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

// Signal light; sends out rings while samples arrive.
Item {
    id: root
    property color accent: Look.green
    property bool active: false
    width: Theme.itemSizeMedium
    height: width

    Repeater {
        model: 3
        Rectangle {
            anchors.centerIn: parent
            width: orb.width * (1.4 + index * 0.5); height: width; radius: width / 2
            color: Look.tint(root.accent, 0.12)
        }
    }
    Rectangle {
        id: orb
        anchors.centerIn: parent
        width: Theme.paddingLarge * 1.4; height: width; radius: width / 2
        color: root.accent
    }
    Repeater {
        model: root.active ? 2 : 0
        Rectangle {
            id: ring
            anchors.centerIn: parent
            width: orb.width; height: width; radius: width / 2
            color: "transparent"
            border { width: 2; color: root.accent }
            SequentialAnimation {
                running: root.active && Qt.application.active
                PauseAnimation { duration: index * 700 }
                ParallelAnimation {
                    loops: Animation.Infinite
                    NumberAnimation { target: ring; property: "scale"; from: 1; to: 3.4; duration: 1400 }
                    NumberAnimation { target: ring; property: "opacity"; from: 0.7; to: 0; duration: 1400 }
                }
            }
        }
    }
}
