import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// The red section: everything that changes the connected device.
Page {
    id: root
    readonly property var d: session.danger
    allowedOrientations: Orientation.All

    Rectangle { anchors.fill: parent; color: "#2a1115" }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge
        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge
            PageHeader { title: qsTr("Eingriffe"); titleColor: Look.red }
            HazardStripe {}
            Section {
                accent: Look.red
                Label { text: qsTr("Roter Bereich"); color: Look.red; font { pixelSize: Theme.fontSizeLarge; bold: true } }
                Note {
                    x: 0; color: Theme.primaryColor; font.pixelSize: Theme.fontSizeSmall
                    text: qsTr("Alles hier greift in das laufende Gerät ein. Steht sein Programm, regelt niemand mehr Temperatur, Drehzahl oder Spannung. <b>Heizungen, Motoren, Netzteile und Ähnliches vorher abklemmen.</b>")
                }
                Note { x: 0; text: qsTr("Bei einem STM32F1 mit aktivem Ausleseschutz (RDP) kann schon der erste Zugriff, also auch das Freigeben, sein Programm bis zum Aus- und Einschalten hängen lassen.") }
                Note { x: 0; text: qsTr("Rot gefüllte Knöpfe mit Warnzeichen verändern etwas am Gerät. In den Flash schreibt ProperProbe nicht.") }
                RiskSwitch {
                    text: qsTr("Verstanden, Eingriffe bis zum Trennen freigeben")
                    automaticCheck: false
                    checked: root.d.unlocked
                    enabled: !root.d.active
                    onClicked: root.d.unlocked = !root.d.unlocked
                }
            }
            Note { visible: text.length > 0; text: root.d.message; color: Look.blue; font.pixelSize: Theme.fontSizeSmall }

            Section {
                accent: Look.red
                Label { text: qsTr("Prozessor"); font.bold: true }
                Note { x: 0; visible: !root.d.available; text: qsTr("Geht nur mit einem STM32F1, dem seine BSDL-Datei zugeordnet ist.") }
                Label {
                    visible: root.d.available
                    width: parent.width; wrapMode: Text.Wrap
                    text: root.d.stateName
                    color: root.d.active ? Look.red : root.d.state === "off" ? Look.green : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeLarge
                }
                Flow {
                    width: parent.width; spacing: Theme.paddingMedium
                    enabled: root.d.available && root.d.unlocked && !root.d.busy
                    RiskButton { text: qsTr("Anhalten"); enabled: parent.enabled && (!root.d.active || root.d.state === "ram"); onClicked: root.d.halt() }
                    RiskButton { text: qsTr("Weiterlaufen"); enabled: parent.enabled && (root.d.state === "halted" || root.d.state === "ramHalted"); onClicked: root.d.resume() }
                    RiskButton { text: qsTr("Reset, zurück zum Original"); enabled: parent.enabled; onClicked: root.d.restart() }
                }
                Grid {
                    visible: root.d.registers.length > 0
                    columns: root.isLandscape ? 4 : 2; columnSpacing: Theme.paddingLarge
                    Repeater {
                        model: root.d.registers
                        Label { text: modelData[0] + "  " + modelData[1]; font { family: "monospace"; pixelSize: Theme.fontSizeExtraSmall } }
                    }
                }
                Note { x: 0; text: qsTr("Beim Trennen läuft ein angehaltener Prozessor weiter. Zieht man den Adapter einfach ab, bleibt er stehen, bis das Gerät aus- und eingeschaltet wird.") }
            }

            Section {
                accent: Look.red
                Label { text: qsTr("Programm ins RAM laden"); font.bold: true }
                Note { x: 0; text: qsTr("Der Chip wird zurückgesetzt und startet dann das gewählte Programm. Der Flash bleibt unberührt, solange dieses Programm nicht selbst hineinschreibt. Nach einem Reset oder dem Einschalten läuft wieder das Original.") }
                Label { visible: root.d.fileName.length > 0; width: parent.width; wrapMode: Text.WrapAnywhere; text: root.d.fileName; font.pixelSize: Theme.fontSizeSmall }
                Note { x: 0; visible: text.length > 0; text: root.d.fileInfo; color: root.d.fileUsable ? Look.green : Look.orange }
                Pill {
                    text: qsTr("Datei wählen …"); accent: Look.blue; enabled: !root.d.busy
                    onClicked: pageStack.push(Qt.resolvedUrl("FilesPage.qml"), { title: qsTr("Programm für das RAM wählen"), patterns: "*.elf *.axf *.hex *.bin",
                                                                                picked: function(file) { session.danger.openFile(file) } })
                }
                RiskButton {
                    text: qsTr("Laden und starten") + (root.d.busy && root.d.progress > 0 ? "  " + Math.round(root.d.progress * 100) + " %" : "")
                    enabled: root.d.available && root.d.unlocked && root.d.fileUsable && !root.d.busy
                    onClicked: root.d.runFile()
                }
            }

            Section {
                accent: Look.red
                Label { text: qsTr("Pins treiben (EXTEST)"); font.bold: true }
                Note { x: 0; text: qsTr("ProperProbe bestimmt dann alle Pins eines Chips, nicht mehr sein Programm. Vorher kommt noch eine Abfrage.") }
                Repeater {
                    model: session.devices
                    RiskButton {
                        visible: !!modelData.name
                        enabled: root.d.unlocked && !root.d.active && !session.busy && modelData.instruction !== "EXTEST"
                        text: index + " · " + modelData.name
                        onClicked: pageStack.push(Qt.resolvedUrl("ExtestDialog.qml"), { device: index })
                    }
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
