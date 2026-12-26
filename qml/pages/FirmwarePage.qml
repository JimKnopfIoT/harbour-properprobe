import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// New firmware for the adapters themselves.
Page {
    id: root
    readonly property var f: session.firmware
    property int chosen: 0
    readonly property var device: chosen < f.devices.length ? f.devices[chosen] : null
    readonly property bool fits: device !== null && f.fileKind === device.kind
    readonly property bool husky: device !== null && device.kind === "husky"
    readonly property bool pico: device !== null && device.kind === "pico"
    readonly property var steps: [qsTr("Probelauf im RAM"), qsTr("Löschen"), qsTr("Schreiben"), qsTr("Vergleichen"), qsTr("Neustart")]
    allowedOrientations: Orientation.All
    backNavigation: !f.busy // an aborted update has to be repeated
    onDeviceChanged: understood.checked = false
    Component.onCompleted: f.refresh()

    SpaceBackground {}

    SilicaFlickable {
        id: view
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge
        PullDownMenu {
            enabled: !root.f.busy
            MenuItem { text: qsTr("Geräte neu suchen"); onClicked: root.f.refresh() }
        }
        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge
            PageHeader { title: qsTr("Firmware"); description: qsTr("Neue Firmware für JTAGulator, Husky oder Pico") }
            Section {
                visible: root.f.busy || root.f.message.length > 0 || root.f.done
                accent: root.f.done && !root.f.busy ? Look.green : Look.red
                Label { visible: root.f.busy || root.f.done; text: root.f.busy ? qsTr("NICHT ABZIEHEN") : qsTr("FERTIG"); color: parent.parent.accent; font { pixelSize: Theme.fontSizeLarge; bold: true } }
                Label {
                    width: parent.width; wrapMode: Text.Wrap; font.pixelSize: Theme.fontSizeSmall
                    text: root.f.busy ? (root.f.step >= 0 ? root.steps[root.f.step] + "  " + Math.round(root.f.progress * 100) + " %" : "")
                        : root.f.done && root.f.trial ? qsTr("Die Datei läuft. Dauerhaft geschrieben wurde nichts, nach dem nächsten Neustart läuft wieder die alte Firmware.")
                        : root.f.done ? qsTr("Die neue Firmware ist geschrieben und geprüft, das Gerät läuft wieder.") : root.f.message
                }
                Rectangle { visible: root.f.busy; width: parent.width * root.f.progress; height: Theme.paddingSmall / 2; color: Look.red }
            }
            Section {
                accent: Look.orange
                enabled: !root.f.busy
                Label { text: qsTr("1. Gerät"); font.bold: true }
                Repeater {
                    model: root.f.devices
                    Pill { text: modelData.name + "  ·  " + modelData.info; active: root.chosen === index; accent: active ? Look.green : Look.blue; onClicked: root.chosen = index }
                }
                Note { x: 0; visible: root.f.devices.length === 0; text: qsTr("Kein JTAGulator, Husky oder Pico angeschlossen. Ein Pico ohne blueTag: BOOTSEL halten und anstecken.") }
                Note {
                    x: 0; color: Look.orange
                    visible: root.husky && root.device.port.length > 0
                    text: qsTr("So melden sich auch andere Geräte mit einem Atmel-Chip, zum Beispiel ein Arduino Due. Nur fortfahren, wenn das wirklich der Husky ist.")
                }
            }
            Section {
                accent: Look.orange
                enabled: !root.f.busy
                Label { text: qsTr("2. Datei"); font.bold: true }
                Label { visible: text.length > 0; width: parent.width; wrapMode: Text.WrapAnywhere; text: root.f.fileName; font.pixelSize: Theme.fontSizeSmall }
                Note { x: 0; visible: text.length > 0; text: root.f.fileInfo; color: root.f.fileKind ? Look.green : Look.orange }
                Note { x: 0; visible: root.f.fileKind.length > 0 && root.device !== null && !root.fits; text: qsTr("Die Datei passt nicht zum gewählten Gerät."); color: Look.orange }
                Pill {
                    text: qsTr("Datei wählen …"); accent: Look.blue
                    onClicked: pageStack.push(Qt.resolvedUrl("FilesPage.qml"), { title: qsTr("Firmware wählen"), patterns: "*.eeprom *.bin *.uf2",
                                                                                picked: function(file) { understood.checked = false; session.firmware.openFile(file) } })
                }
                Note {
                    x: 0
                    textFormat: Text.StyledText
                    text: qsTr("JTAGulator: Datei JTAGulator.eeprom von %1. Husky: Datei mcufw.bin aus der ChipWhisperer-Software, Ordner hardware/firmware/cwhusky, siehe %2. Raspberry Pi Pico: Datei blueTag-….uf2 von %3.")
                          .arg("<a href=\"https://github.com/grandideastudio/jtagulator\">grandideastudio/jtagulator</a>")
                          .arg("<a href=\"https://github.com/newaetech/chipwhisperer\">newaetech/chipwhisperer</a>")
                          .arg("<a href=\"https://github.com/Aodrulez/blueTag\">Aodrulez/blueTag</a>")
                }
            }
            HazardStripe {}
            Section {
                accent: Look.red
                enabled: !root.f.busy
                Label { text: qsTr("3. Laden"); font.bold: true }
                Pill {
                    visible: !root.husky && !root.pico
                    accent: Look.blue; text: qsTr("Nur im RAM testen"); enabled: root.fits && !root.f.busy
                    onClicked: { root.f.start(root.device, true); view.contentY = 0 }
                }
                Note {
                    x: 0
                    text: root.pico
                          ? qsTr("• Die alte Firmware wird überschrieben und lässt sich vorher nicht sichern.\n• Der Bootloader ist fest im Chip. Bricht das Schreiben ab, startet er von selbst, und der Vorgang lässt sich wiederholen.\n• Dauert wenige Sekunden. Währenddessen nicht abziehen.")
                          : root.husky
                          ? qsTr("• Der Husky löscht zuerst seine alte Firmware, sie lässt sich vorher nicht sichern.\n• Bricht es ab, bleibt er im Bootloader. Der ist fest im Chip, der Vorgang lässt sich dann wiederholen.\n• Dauert wenige Sekunden. Währenddessen nicht abziehen.")
                          : qsTr("• Die neue Firmware läuft zuerst zur Probe im RAM. Nur wenn sie dort antwortet, wird sie dauerhaft geschrieben.\n• Die alte Firmware lässt sich vorher nicht sichern.\n• Der Bootloader ist fest im Chip. Bricht das Schreiben ab, lässt es sich wiederholen.\n• Dauert etwa eine halbe Minute. Währenddessen nicht abziehen.")
                }
                RiskSwitch { id: understood; text: qsTr("Verstanden, die Firmware ersetzen"); enabled: root.fits }
                RiskButton {
                    text: qsTr("Dauerhaft schreiben")
                    enabled: root.fits && understood.checked && !root.f.busy
                    onClicked: { understood.checked = false; root.f.start(root.device, false); view.contentY = 0 }
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
