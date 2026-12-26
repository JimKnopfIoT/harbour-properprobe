import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Several pins as one hex value.
Dialog {
    id: root
    property var all: []
    property var members: []
    property bool output: false
    allowedOrientations: Orientation.All
    canAccept: field.text.length > 0 && members.length > 1
    onAccepted: session.addBus(field.text, members, output)
    Component.onCompleted: { var s = session.suggestBus(all); members = s.pins; output = s.output; field.text = s.name }
    SpaceBackground {}
    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height
        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingMedium
            DialogHeader { title: qsTr("Bus aus %1 Pins").arg(root.members.length); acceptText: qsTr("Hinzufügen") }
            TextField { id: field; width: parent.width; label: qsTr("Name"); placeholderText: label; inputMethodHints: Qt.ImhNoPredictiveText }
            Note { text: qsTr("Höchstes Bit zuerst: ") + session.labels(root.members).join(", ") }
            Flow {
                x: Theme.horizontalPageMargin; width: parent.width - 2 * x
                spacing: Theme.paddingMedium
                Pill { text: qsTr("Reihenfolge umkehren"); onClicked: { var m = []; for (var i = root.members.length - 1; i >= 0; --i) m.push(root.members[i]); root.members = m } }
                Pill { text: root.output ? qsTr("Ausgangstreiber") : qsTr("Pegel am Pin"); accent: root.output ? Look.orange : Look.green; onClicked: root.output = !root.output }
            }
            Note { text: qsTr("Pegel oder Ausgangstreiber: was gezeigt wird, wenn ein Pin beides hat.") }
        }
    }
}
