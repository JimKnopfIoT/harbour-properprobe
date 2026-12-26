import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Read protection, memory map and memory contents of the chip.
Page {
    id: page
    readonly property var q: session.queries
    readonly property color accent: q.protection === "on" ? Look.red : q.protection === "off" ? Look.green : Look.grey
    function size(n) { return n === 0 ? "" : n < 1024 ? qsTr("%1 Byte").arg(n) : (n / 1024) + " KB" }
    allowedOrientations: Orientation.All

    SpaceBackground {}

    SilicaListView {
        id: list
        anchors.fill: parent
        model: page.q.dumpRows

        header: Column {
            width: list.width
            spacing: Theme.paddingMedium
            PageHeader { title: qsTr("Abfragen") }
            Card {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                height: head.height + 2 * Theme.paddingLarge
                accent: page.accent
                Column {
                    id: head
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.paddingLarge }
                    spacing: Theme.paddingSmall
                    Label {
                        width: parent.width; wrapMode: Text.Wrap
                        text: page.q.protection === "on" ? qsTr("Ausleseschutz (RDP) ist aktiv")
                            : page.q.protection === "off" ? qsTr("Ausleseschutz (RDP) ist aus") : qsTr("Ausleseschutz (RDP) unbekannt")
                        color: page.q.protection === "unknown" ? Theme.primaryColor : page.accent
                        font.pixelSize: Theme.fontSizeLarge
                    }
                    Label {
                        width: parent.width; wrapMode: Text.Wrap
                        visible: text.length > 0
                        text: !page.q.available ? qsTr("Geht nur mit einem STM32F1, dem seine BSDL-Datei zugeordnet ist.")
                            : page.q.protection === "on" ? qsTr("Das Programm im Flash lässt sich nicht auslesen. Falls das Gerät jetzt hängt, einmal aus- und einschalten.")
                            : page.q.protection === "off" ? "" : qsTr("Liest nur Register, schreibt nichts in den Speicher und hält den Prozessor nicht an.")
                        color: Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeSmall
                    }
                    Pill {
                        text: qsTr("Ausleseschutz prüfen")
                        enabled: page.q.available && !page.q.busy
                        onClicked: pageStack.push(warning, { wanted: -1 })
                    }
                    Label {
                        width: parent.width; wrapMode: Text.Wrap
                        visible: text.length > 0
                        text: page.q.message
                        color: Theme.secondaryHighlightColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }
                    Repeater {
                        model: page.q.facts
                        Label {
                            width: head.width; wrapMode: Text.Wrap
                            text: modelData[0] + ":  " + modelData[1]
                            color: Theme.secondaryColor
                            font.pixelSize: Theme.fontSizeExtraSmall
                        }
                    }
                }
            }
            SectionHeader { visible: page.q.regions.length > 0; text: qsTr("Speicherkarte") }
            Repeater {
                model: page.q.regions
                Card {
                    id: region
                    property var info: modelData
                    x: Theme.horizontalPageMargin
                    width: list.width - 2 * x
                    height: Math.max(texts.height, Theme.itemSizeExtraSmall) + 2 * Theme.paddingMedium
                    accent: !info.known ? Look.grey : info.readable ? Look.green : info.size > 0 ? Look.red : Look.grey
                    Column {
                        id: texts
                        anchors { left: parent.left; right: read.left; margins: Theme.paddingLarge; verticalCenter: parent.verticalCenter }
                        Label { width: parent.width; text: region.info.name; truncationMode: TruncationMode.Fade; font.pixelSize: Theme.fontSizeSmall }
                        Label {
                            width: parent.width; wrapMode: Text.Wrap
                            text: region.info.start + (region.info.size > 0 ? "  ·  " + page.size(region.info.size) : "") + (region.info.note ? "  ·  " + region.info.note : "")
                            color: Theme.secondaryColor
                            font.pixelSize: Theme.fontSizeTiny
                        }
                    }
                    Pill {
                        id: read
                        anchors { right: parent.right; rightMargin: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                        visible: region.info.readable
                        enabled: !page.q.busy
                        text: qsTr("Abzug")
                        // The first access to the chip needs the warning.
                        onClicked: region.info.known ? page.q.dump(index) : pageStack.push(warning, { wanted: index })
                    }
                }
            }
            SectionHeader { visible: page.q.dumpName.length > 0; text: page.q.dumpName + (page.q.busy ? "  ·  " + Math.round(page.q.progress * 100) + " %" : "") }
            Row {
                x: Theme.horizontalPageMargin
                visible: page.q.dumpName.length > 0
                Pill { visible: page.q.busy; text: qsTr("Abbrechen"); accent: Look.orange; onClicked: page.q.cancel() }
                Pill {
                    visible: !page.q.busy && page.q.dumpRows > 0
                    text: qsTr("In Dokumente speichern"); accent: Look.blue
                    onClicked: pageStack.push(Qt.resolvedUrl("SaveDialog.qml"), { title: qsTr("Speicherabzug speichern"), name: phone.freshName("memory"), ending: ".bin",
                    save: function(file) { page.q.save(file); return page.q.message } })
                }
            }
            Item { width: 1; height: Theme.paddingSmall }
        }

        delegate: Label {
            x: Theme.paddingMedium
            width: list.width - 2 * x
            text: page.q.row(index)
            textFormat: Text.PlainText
            font { family: "monospace"; pixelSize: Theme.fontSizeTiny }
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 8
        }
        VerticalScrollDecorator {}
    }

    Component {
        id: warning
        Dialog {
            property int wanted: -1 // region to read, -1: only check
            onAccepted: wanted < 0 ? page.q.check() : page.q.dump(wanted)
            Column {
                width: parent.width
                spacing: Theme.paddingLarge
                DialogHeader { acceptText: wanted < 0 ? qsTr("Trotzdem prüfen") : qsTr("Trotzdem lesen") }
                Label {
                    x: Theme.horizontalPageMargin; width: parent.width - 2 * x; wrapMode: Text.Wrap
                    text: qsTr("Das Gerät könnte dabei stehen bleiben")
                    color: Look.orange; font.pixelSize: Theme.fontSizeLarge
                }
                Label {
                    x: Theme.horizontalPageMargin; width: parent.width - 2 * x; wrapMode: Text.Wrap
                    text: qsTr("Die Abfrage schaltet den Debug-Anschluss des Chips ein. Ist der Ausleseschutz aktiv, sperrt der Chip dann Teile seines Flash, auch für das eigene Programm. Es kann bis zum Aus- und Einschalten hängen, und Ausgänge bleiben, wie sie gerade sind. Heizungen, Motoren und Ähnliches deshalb vorher abklemmen.")
                    color: Theme.secondaryColor
                }
            }
        }
    }
}
