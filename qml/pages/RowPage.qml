import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// What can be done with one line of the waveforms.
Page {
    id: page
    property var info: ({})
    readonly property bool bus: info.bits > 0
    readonly property int row: info.row === undefined ? -1 : info.row
    allowedOrientations: Orientation.All
    // Moving or removing changes the numbers of the rows.
    function leave() { pageStack.pop() }

    SpaceBackground {}

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge
        Column {
            id: content
            width: parent.width
            PageHeader {
                title: page.info.label || ""
                description: (page.bus ? qsTr("%1 Bit").arg(page.info.bits) + "  ·  " + page.info.number : "Pin " + (page.info.number || "?")) + (page.info.finding ? "  ·  " + page.info.finding : "")
            }
            BackgroundItem {
                visible: !page.bus
                onClicked: pageStack.replace(Qt.resolvedUrl("LinePage.qml"), { pin: page.info.pin })
                Label { x: Theme.horizontalPageMargin; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Schnell abtasten und Daten zeigen"); color: Look.green }
            }
            BackgroundItem {
                visible: !page.bus
                onClicked: pageStack.replace(Qt.resolvedUrl("RenameDialog.qml"), { pin: page.info.pin, name: page.info.label })
                Label { x: Theme.horizontalPageMargin; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Benennen") }
            }
            SectionHeader { text: qsTr("Reihenfolge") }
            Row {
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingMedium
                Pill { text: qsTr("▲ Nach oben"); enabled: page.row > 0; onClicked: { session.waves.move(page.row, page.row - 1); page.leave() } }
                Pill { text: qsTr("▼ Nach unten"); enabled: page.row < session.waves.count - 1; onClicked: { session.waves.move(page.row, page.row + 1); page.leave() } }
                Pill { text: qsTr("✕ Entfernen"); accent: Look.orange; onClicked: { session.waves.removeRow(page.row); page.leave() } }
            }
            SectionHeader { text: qsTr("Triggerbedingung") }
            ComboBox {
                visible: !page.bus
                label: qsTr("Auslösen bei")
                currentIndex: page.info.trigger || 0
                menu: ContextMenu {
                    MenuItem { text: qsTr("Keine Bedingung") }
                    MenuItem { text: qsTr("↑  Steigende Flanke") }
                    MenuItem { text: qsTr("↓  Fallende Flanke") }
                    MenuItem { text: qsTr("↕  Beide Flanken") }
                    MenuItem { text: qsTr("1  High") }
                    MenuItem { text: qsTr("0  Low") }
                }
                onCurrentIndexChanged: if (page.row >= 0 && !page.bus && currentIndex !== page.info.trigger) session.waves.setTrigger(page.row, currentIndex)
            }
            TextField {
                visible: page.bus
                width: parent.width
                property bool wrong: false
                text: page.info.match || ""
                errorHighlight: wrong
                label: wrong ? qsTr("Höchstens %1 Hex-Ziffern und X, aber nicht nur X").arg(Math.ceil(page.info.bits / 4)) : qsTr("Hex-Wert, X = beliebig, leer = keine Bedingung")
                placeholderText: label
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferUppercase
                onTextChanged: if (page.bus) wrong = !session.waves.setMatch(page.row, text)
                EnterKey.iconSource: "image://theme/icon-m-enter-close"
                EnterKey.onClicked: focus = false
            }
            BackgroundItem {
                onClicked: pageStack.replace(Qt.resolvedUrl("TriggerPage.qml"))
                Label { x: Theme.horizontalPageMargin; anchors.verticalCenter: parent.verticalCenter; text: qsTr("Trigger einrichten und starten"); color: Look.orange }
            }
            Item { visible: drive.visible; width: 1; height: Theme.paddingLarge }
            HazardStripe { visible: drive.visible }
            Section {
                id: drive
                visible: page.info.drivable > 0
                accent: Look.red
                RiskButton {
                    text: qsTr("Wert setzen")
                    onClicked: pageStack.replace(Qt.resolvedUrl("DriveDialog.qml"), page.bus
                        ? { row: page.row, bits: page.info.bits, label: page.info.label, canZ: page.info.drivable > 1 }
                        : { pin: page.info.pin, label: page.info.label, canZ: page.info.drivable > 1 })
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
