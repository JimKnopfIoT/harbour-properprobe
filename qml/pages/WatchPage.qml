import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// A few pins, large.
Page {
    id: page
    allowedOrientations: Orientation.All

    SpaceBackground {}

    SilicaGridView {
        id: grid
        anchors.fill: parent
        cellWidth: width / (page.isLandscape ? 4 : 2)
        cellHeight: Theme.itemSizeHuge * 1.2
        model: session.watch
        header: PageHeader { title: qsTr("Beobachten") }
        PullDownMenu { MenuItem { text: qsTr("Alle Zähler auf null"); onClicked: session.zeroAllChanges() } }
        delegate: Item {
            readonly property string value: model.inValue || model.outValue
            readonly property color tone: value === "1" ? (model.inValue ? Look.green : Look.orange) : value === "0" ? Look.grey : value === "–" ? Look.red : Look.blue
            readonly property int pin: model.pin
            width: grid.cellWidth; height: grid.cellHeight
            Card {
                anchors { fill: parent; margins: Theme.paddingSmall }
                accent: tone
                color: Look.tint(tone, value === "1" ? 0.14 : 0.04)
                Label {
                    anchors { left: parent.left; right: close.left; top: parent.top; margins: Theme.paddingMedium }
                    text: model.label; color: Theme.secondaryColor; font.pixelSize: Theme.fontSizeSmall; truncationMode: TruncationMode.Fade
                }
                Label {
                    anchors { left: parent.left; bottom: parent.bottom; margins: Theme.paddingLarge }
                    text: value; color: tone; font.pixelSize: value.length > 1 ? Theme.fontSizeLarge : Theme.fontSizeHuge
                }
                MouseArea {
                    anchors { right: parent.right; bottom: parent.bottom }
                    width: parent.width / 2; height: parent.height / 2
                    onClicked: session.zeroChanges(pin)
                    Column {
                        anchors { right: parent.right; bottom: parent.bottom; margins: Theme.paddingMedium }
                        Label { anchors.right: parent.right; text: "↺ " + model.changes; font.pixelSize: Theme.fontSizeMedium }
                        Label { anchors.right: parent.right; text: qsTr("Wechsel"); color: Theme.secondaryColor; font.pixelSize: Theme.fontSizeTiny }
                    }
                }
                MouseArea {
                    id: close
                    anchors { right: parent.right; top: parent.top }
                    width: Theme.itemSizeExtraSmall; height: width
                    onClicked: session.toggleWatch(pin)
                    Label { anchors.centerIn: parent; text: "✕"; color: Theme.secondaryColor }
                }
            }
        }
        ViewPlaceholder { enabled: grid.count === 0; text: qsTr("Pin in der Liste lange drücken") }
        VerticalScrollDecorator {}
    }
}
