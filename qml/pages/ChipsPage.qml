import QtQuick 2.6
import Sailfish.Silica 1.0
import ProperProbe 1.0
import "../components"

// Every chip with a BSDL file, side by side.
Page {
    id: page
    readonly property var shown: {
        var l = []
        for (var i = 0; i < session.devices.length; ++i)
            if (session.devices[i].name) l.push(i)
        return l
    }
    readonly property int columns: Math.max(1, Math.round(Math.sqrt(shown.length * width / Math.max(1, height - head.height))))
    allowedOrientations: Orientation.All

    SpaceBackground {}
    PageHeader { id: head; title: qsTr("Alle Chips"); description: qsTr("Chip antippen vergrößert ihn") }
    Grid {
        anchors { top: head.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: Theme.paddingSmall }
        columns: page.columns
        Repeater {
            model: page.shown
            BackgroundItem {
                readonly property var info: session.devices[modelData] || ({})
                width: parent.width / page.columns
                height: parent.height / Math.ceil(page.shown.length / page.columns)
                onClicked: pageStack.push(Qt.resolvedUrl("ChipPage.qml"), { device: modelData })
                Label {
                    id: name
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    truncationMode: TruncationMode.Fade
                    text: modelData + "  ·  " + (info.name || "")
                    font { pixelSize: Theme.fontSizeExtraSmall; bold: true }
                }
                PackageItem {
                    anchors { top: name.bottom; bottom: mode.top; left: parent.left; right: parent.right }
                    clip: true
                    probe: session
                    device: modelData
                    fontSize: Theme.fontSizeTiny * 0.7
                }
                Label {
                    id: mode
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                    text: info.instruction || ""
                    color: text === "EXTEST" ? Look.red : text === "SAMPLE" ? Look.green : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeTiny
                }
            }
        }
    }
}
