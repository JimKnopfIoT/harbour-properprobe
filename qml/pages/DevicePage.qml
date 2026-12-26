import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Everything known about one chip, and what it is told to do.
Page {
    id: page
    property int device: 0
    property var info: session.deviceDetails(device)
    readonly property var chip: session.devices[device] || ({})
    readonly property bool driving: chip.instruction === "EXTEST"
    allowedOrientations: Orientation.All
    Connections { target: session; onDevicesChanged: page.info = session.deviceDetails(page.device) }

    function rows() {
        var i = page.info
        if (!i.idcode) return []
        var r = [[qsTr("Position"), qsTr("%1 (0 liegt am TDO)").arg(i.index)], ["IDCODE", i.idcode]]
        if (i.part) {
            r.push([qsTr("Hersteller"), (i.maker ? i.maker + "  ·  " : "") + i.makerCode])
            r.push([qsTr("Bauteil, Version"), i.part + "  ·  " + i.version])
        }
        r.push([qsTr("IR-Länge"), String(i.irLength || "?")])
        r.push([qsTr("Befehl jetzt"), i.instruction])
        if (!i.name) return r
        r.push([qsTr("BSDL-Datei"), i.path || qsTr("eingebaut")])
        r.push([qsTr("Entity"), i.name])
        r.push([qsTr("Boundary-Register"), qsTr("%1 Zellen: %2 Eingänge, %3 Ausgänge, %4 Freigaben, %5 intern")
                    .arg(i.boundaryLength).arg(i.cells.inputs).arg(i.cells.outputs).arg(i.cells.controls).arg(i.cells.inner)])
        r.push([qsTr("Pins"), qsTr("%1 sichtbar, %2 ohne Zelle").arg(i.observable).arg(i.fixed)])
        if (i.irCapture) r.push([qsTr("IR-Capture"), i.irCapture])
        r.push([qsTr("Befehle"), i.instructions.join("\n")])
        if (i.warnings.length) r.push([qsTr("Hinweise"), i.warnings.join("\n")])
        return r
    }

    SpaceBackground {}

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge
        Column {
            id: content
            width: parent.width
            PageHeader { title: qsTr("Chip %1").arg(page.device); description: page.chip.name || "" }
            ComboBox {
                visible: !!page.chip.name && page.chip.packages.length > 1
                label: qsTr("Gehäuse")
                value: page.chip.package || qsTr("wählen")
                menu: ContextMenu {
                    Repeater {
                        model: page.chip.packages
                        MenuItem { text: modelData; onClicked: session.setPackage(page.device, modelData) }
                    }
                }
            }
            ComboBox {
                visible: !!page.chip.name
                label: qsTr("Bauform")
                description: qsTr("Die BSDL-Datei nennt keine Bauform, sie wird aus den Pin-Nummern geraten")
                currentIndex: page.chip.shape || 0
                menu: ContextMenu {
                    MenuItem { text: qsTr("Automatisch"); onClicked: session.setShape(page.device, 0) }
                    MenuItem { text: qsTr("Raster (BGA)"); onClicked: session.setShape(page.device, 1) }
                    MenuItem { text: qsTr("Vier Seiten (QFP)"); onClicked: session.setShape(page.device, 2) }
                    MenuItem { text: "PLCC"; onClicked: session.setShape(page.device, 3) }
                    MenuItem { text: qsTr("Zwei Reihen (SO)"); onClicked: session.setShape(page.device, 4) }
                }
            }
            Repeater {
                model: page.rows()
                DetailItem { label: modelData[0]; value: modelData[1]; alignment: Qt.AlignLeft }
            }
            SectionHeader { visible: !!page.chip.name; text: qsTr("Befehl im Chip") }
            Row {
                visible: !!page.chip.name
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingMedium
                Pill { text: qsTr("Beobachten (SAMPLE)"); active: page.chip.instruction === "SAMPLE"; enabled: !session.busy; onClicked: session.setInstruction(page.device, "SAMPLE") }
                Pill { text: qsTr("Auslassen (BYPASS)"); accent: Look.blue; active: page.chip.instruction === "BYPASS"; enabled: !session.busy; onClicked: session.setInstruction(page.device, "BYPASS") }
            }
            Item { visible: !!page.chip.name; width: 1; height: Theme.paddingLarge }
            HazardStripe { visible: !!page.chip.name }
            Item { visible: !!page.chip.name; width: 1; height: Theme.paddingLarge }
            Section {
                visible: !!page.chip.name
                accent: Look.red
                enabled: !session.busy
                RiskButton { visible: !page.driving; text: qsTr("Pins treiben (EXTEST) …"); onClicked: pageStack.push(Qt.resolvedUrl("ExtestDialog.qml"), { device: page.device }) }
                RiskButton { visible: page.driving; text: qsTr("Alle auf sichere Werte (BSDL)"); onClicked: session.driveSafe(page.device) }
                RiskButton { visible: page.driving; text: qsTr("Alle Ausgänge hochohmig (Z)"); onClicked: session.driveAllZ(page.device) }
                Label { width: parent.width; visible: page.driving; wrapMode: Text.Wrap; text: session.status; color: Look.blue; font.pixelSize: Theme.fontSizeExtraSmall }
            }
        }
        VerticalScrollDecorator {}
    }
}
