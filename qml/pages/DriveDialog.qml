import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Sets a pin, or a row of the waveforms, of a chip in EXTEST. Red: this changes the board.
Page {
    id: root
    property int pin: -1 // a single pin, otherwise the row
    property int row: -1
    property int bits: 1
    property bool canZ: false
    property string label
    allowedOrientations: Orientation.All
    function set(value) {
        if (pin >= 0) session.drivePin(pin, value)
        else session.driveBus(row, value)
    }

    SpaceBackground {}

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height
        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge
            PageHeader { title: qsTr("Wert für %1").arg(root.label); titleColor: Look.red }
            HazardStripe {}
            Section {
                accent: Look.red
                Flow {
                    width: parent.width
                    spacing: Theme.paddingLarge
                    RiskButton { visible: root.bits === 1; text: "0"; onClicked: root.set("0") }
                    RiskButton { visible: root.bits === 1; text: "1"; onClicked: root.set("1") }
                    RiskButton { visible: root.pin >= 0; text: qsTr("Umschalten"); onClicked: root.set("toggle") }
                    RiskButton { visible: root.canZ; text: root.bits > 1 ? qsTr("Alle Z") : "Z"; onClicked: root.set("Z") }
                }
                TextField {
                    id: value
                    visible: root.bits > 1
                    width: parent.width
                    label: qsTr("Hex, z. B. 3F"); placeholderText: label
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhPreferUppercase
                    text: root.row >= 0 ? (session.busHistory(root.row)[0] || "") : ""
                }
                RiskButton { visible: root.bits > 1; enabled: value.text.length > 0; text: qsTr("Setzen"); onClicked: root.set(value.text) }
            }
            Note { visible: root.bits > 1; text: qsTr("Höchstens %1 Hex-Ziffern für %2 Bit. Der Chip gibt den Wert sofort aus.").arg(Math.ceil(root.bits / 4)).arg(root.bits) }
            Note { text: session.status; color: Look.blue }
        }
    }
}
