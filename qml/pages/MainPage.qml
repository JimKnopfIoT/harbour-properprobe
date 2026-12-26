import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    readonly property bool connected: session.state !== "idle"
    readonly property bool free: !session.busy && !session.firmware.busy && !session.pinSearch.busy
    allowedOrientations: Orientation.All
    function open(name, properties) { pageStack.push(Qt.resolvedUrl(name + "Page.qml"), properties || {}) }

    SpaceBackground {}

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem { text: qsTr("Einstellungen"); onClicked: page.open("Settings") }
            MenuItem {
                visible: page.connected
                text: qsTr("Trennen")
                onClicked: session.closeAdapter()
            }
            MenuItem {
                visible: page.connected
                text: qsTr("Aufzeichnung löschen")
                onClicked: session.clear()
            }
            MenuItem {
                visible: page.connected
                text: session.running ? qsTr("Anhalten") : qsTr("Aufzeichnen")
                onClicked: session.running ? session.stop() : session.start()
            }
        }
        PushUpMenu {
            visible: page.connected
            MenuItem { text: qsTr("Projekt speichern"); onClicked: pageStack.push(Qt.resolvedUrl("SaveDialog.qml"), { title: qsTr("Projekt speichern"), name: session.projectName || phone.freshName("board"), ending: ".pprobe",
                    save: function(file) { session.saveProject(file); return session.status } }) }
            MenuItem { text: qsTr("Aufnahme exportieren (VCD)"); enabled: session.endTime > session.beginTime; onClicked: pageStack.push(Qt.resolvedUrl("SaveDialog.qml"), { title: qsTr("Aufnahme exportieren"), name: phone.freshName("waves"), ending: ".vcd",
                    save: function(file) { session.exportVcd(file); return session.status } }) }
            MenuItem { text: qsTr("Kette neu einlesen"); enabled: !session.busy; onClicked: session.rescan() }
            MenuItem { text: qsTr("JTAG-Reset"); enabled: !session.busy; onClicked: session.jtagReset() }
        }

        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader { title: "ProperProbe"; description: session.projectName || qsTr("Pins im laufenden Betrieb beobachten") }

            StatusCard {}

            // The two things needed most, without a menu
            Row {
                visible: page.connected
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                spacing: Theme.paddingMedium
                Pill {
                    width: (parent.width - parent.spacing) / 2
                    height: Theme.itemSizeSmall
                    text: session.running ? "❚❚  " + qsTr("Anhalten") : "●  " + qsTr("Aufzeichnen")
                    accent: session.running ? Look.orange : Look.green
                    enabled: !session.busy
                    onClicked: session.running ? session.stop() : session.start()
                }
                Pill {
                    width: (parent.width - parent.spacing) / 2
                    height: Theme.itemSizeSmall
                    text: "∿  " + qsTr("Aktive Kurven")
                    accent: Look.violet
                    enabled: session.pins.usable > 0
                    onClicked: {
                        if (session.endTime <= session.beginTime) // nothing recorded yet
                            session.start()
                        page.open("Waves", { live: true })
                    }
                }
            }

            Grid {
                id: tiles
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                columns: page.isLandscape ? 4 : 2
                property real cell: width / columns

                Repeater {
                    model: page.connected ? [] : session.adapters
                    Tile {
                        width: tiles.cell
                        glyph: "◎"; title: modelData.name
                        subtitle: modelData.serial ? qsTr("Seriennr. %1").arg(modelData.serial) : qsTr("Verbinden und abtasten")
                        accent: Look.green
                        enabled: page.free
                        onClicked: phone.openAdapter(modelData.id, modelData.serial)
                    }
                }
                Repeater {
                    // Also without a device, to have a look at it.
                    model: page.connected ? [] : session.pinSearch.ports.length > 1 ? session.pinSearch.ports.slice(0, -1) : session.pinSearch.ports
                    Tile {
                        readonly property bool real: modelData.path !== "sim"
                        width: tiles.cell
                        glyph: "◎"; title: modelData.kind === "bluetag" ? "Raspberry Pi Pico" : "JTAGulator"
                        subtitle: real ? qsTr("Pins suchen, %1").arg(modelData.name) : qsTr("nicht angeschlossen, Simulation")
                        accent: real ? Look.green : Look.blue
                        enabled: page.free
                        onClicked: page.open("PinSearch", { port: modelData.path })
                    }
                }
                Tile {
                    visible: !page.connected
                    width: tiles.cell
                    glyph: "◈"; title: qsTr("Demo-Board")
                    subtitle: qsTr("Simulation, keine Hardware nötig")
                    enabled: page.free
                    onClicked: session.openDemo()
                }
                Tile {
                    visible: !page.connected
                    width: tiles.cell
                    glyph: "☲"; title: qsTr("Projekt öffnen")
                    subtitle: qsTr("Gespeicherte Zuordnung laden")
                    enabled: page.free
                    onClicked: page.open("Files", { title: qsTr("Projekt öffnen"), patterns: "*.pprobe", picked: function(file) { session.loadProject(file) } })
                }
                Tile {
                    visible: !page.connected
                    width: tiles.cell
                    glyph: "⟳"; title: qsTr("Adapter suchen")
                    // The last port is the simulated JTAGulator.
                    readonly property int found: session.adapters.length + session.pinSearch.ports.length - 1
                    subtitle: found > 0 ? qsTr("%1 gefunden").arg(found)
                            : phone.present ? qsTr("Angesteckt, noch nicht erkannt") : qsTr("Am USB-Anschluss anstecken")
                    accent: Look.green
                    enabled: page.free
                    onClicked: phone.refresh()
                }
                Tile {
                    visible: !page.connected
                    width: tiles.cell
                    glyph: "⇩"; title: qsTr("Firmware")
                    subtitle: qsTr("Für JTAGulator, Husky, Pico")
                    accent: Look.blue
                    enabled: page.free
                    onClicked: page.open("Firmware")
                }

                Tile {
                    visible: page.connected
                    width: tiles.cell
                    glyph: "☰"; title: qsTr("Pins")
                    subtitle: qsTr("%1 mit Live-Pegel").arg(session.pins.usable)
                    accent: Look.green
                    enabled: session.pins.usable > 0
                    onClicked: page.open("Pins")
                }
                Tile {
                    visible: page.connected
                    width: tiles.cell
                    glyph: "∿"; title: qsTr("Kurven")
                    subtitle: session.waves.count > 0 ? qsTr("%1 ausgewählt").arg(session.waves.count) : qsTr("Antippen und Pins wählen")
                    enabled: session.pins.usable > 0 || session.waves.count > 0
                    onClicked: page.open("Waves")
                }
                Tile {
                    visible: page.connected
                    width: tiles.cell
                    glyph: "▦"; title: qsTr("Chip")
                    subtitle: qsTr("Pegel am Gehäuse")
                    enabled: session.pins.usable > 0
                    onClicked: page.open("Chip")
                }
                Tile {
                    visible: page.connected
                    width: tiles.cell
                    glyph: "◉"; title: qsTr("Beobachten")
                    subtitle: session.watch.count > 0 ? qsTr("%1 Pins groß").arg(session.watch.count) : qsTr("Pin in der Liste lange drücken")
                    enabled: session.watch.count > 0
                    onClicked: page.open("Watch")
                }
                Tile {
                    visible: page.connected
                    width: tiles.cell
                    glyph: "⇄"; title: qsTr("JTAG")
                    subtitle: qsTr("Verkehr zum Chip")
                    accent: Look.violet
                    onClicked: page.open("Jtag")
                }
                Tile {
                    visible: page.connected
                    width: tiles.cell
                    glyph: "⇅"; title: qsTr("I²C")
                    subtitle: qsTr("Mitschnitt beim Einschalten")
                    accent: Look.violet
                    enabled: session.pins.usable > 0
                    onClicked: page.open("Bus")
                }
                Tile {
                    visible: page.connected
                    width: tiles.cell
                    glyph: "?"; title: qsTr("Abfragen")
                    subtitle: qsTr("Ausleseschutz und Speicher")
                    accent: Look.violet
                    onClicked: page.open("Query")
                }
            }

            SectionHeader { visible: page.connected; text: qsTr("JTAG-Kette") }

            Repeater {
                model: session.devices
                Section {
                    id: chip
                    readonly property bool driving: modelData.instruction === "EXTEST"
                    accent: modelData.warning || driving ? Look.red : modelData.name ? Look.green : modelData.debugPort ? Look.grey : Look.orange
                    Label {
                        width: parent.width
                        text: index + "  ·  " + (modelData.name || (modelData.debugPort ? qsTr("ARM-Debug-Anschluss") : modelData.maker || qsTr("Unbekannter Chip")))
                        font.bold: true
                        truncationMode: TruncationMode.Fade
                    }
                    Label {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: modelData.warning || (modelData.idcode + "  ·  IR " + (modelData.irLength || "?") + (modelData.package ? "  ·  " + modelData.package : ""))
                        color: modelData.warning ? Look.red : Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }
                    Label {
                        visible: !!modelData.name
                        width: parent.width
                        text: chip.driving ? qsTr("EXTEST · ProperProbe steuert die Pins") : modelData.instruction === "SAMPLE" ? qsTr("SAMPLE · nur beobachten")
                            : modelData.instruction === "BYPASS" ? qsTr("BYPASS · ausgelassen") : modelData.instruction
                        color: chip.driving ? Look.red : modelData.instruction === "SAMPLE" ? Look.green : Theme.secondaryColor
                        font { pixelSize: Theme.fontSizeExtraSmall; bold: chip.driving }
                    }
                    Label {
                        visible: modelData.debugPort
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: qsTr("Gehört zum ARM-Chip in dieser Kette und hat keine eigenen Pins. Eine BSDL-Datei ist nicht nötig.")
                        color: Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }
                    Flow {
                        width: parent.width
                        spacing: Theme.paddingMedium
                        Pill {
                            visible: !!modelData.name
                            text: qsTr("Chip-Ansicht")
                            onClicked: page.open("Chip", { device: index })
                        }
                        Pill {
                            text: qsTr("Eigenschaften"); accent: Look.blue
                            onClicked: page.open("Device", { device: index })
                        }
                        Pill {
                            visible: !session.demo && !modelData.debugPort
                            text: qsTr("BSDL-Datei"); accent: Look.blue
                            enabled: !session.running // another file discards the recording
                            onClicked: page.open("Bsdl", { device: index })
                        }
                        Pill {
                            visible: !!modelData.name
                            text: qsTr("Pin-Namen"); accent: Look.blue
                            onClicked: {
                                var device = index
                                page.open("Files", { title: qsTr("Pin-Namen übernehmen"), patterns: "*.qsf *.ucf *.xdc",
                                                     picked: function(file) { session.importNames(device, file) } })
                            }
                        }
                    }
                    Label {
                        visible: session.running && !session.demo && !modelData.debugPort
                        text: qsTr("BSDL-Datei wechseln: zuerst anhalten")
                        color: Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeTiny
                    }
                }
            }

            // Kept apart from everything above, which only watches.
            Item { visible: page.connected; width: 1; height: Theme.paddingLarge }
            HazardStripe { visible: page.connected }
            Section {
                visible: page.connected
                accent: Look.red
                Label { text: qsTr("Roter Bereich"); color: Look.red; font.bold: true }
                Label {
                    width: parent.width; wrapMode: Text.Wrap
                    text: qsTr("Prozessor anhalten, Programm ins RAM laden, Pins treiben: alles, was das Gerät verändert.")
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                }
                RiskButton { text: qsTr("Eingriffe"); onClicked: page.open("Danger") }
            }
        }
        VerticalScrollDecorator {}
    }
}
