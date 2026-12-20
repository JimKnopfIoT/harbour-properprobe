import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    allowedOrientations: Orientation.All

    SpaceBackground {}

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: qsTr("Einstellungen")
                onClicked: pageStack.push(Qt.resolvedUrl("SettingsPage.qml"))
            }
            MenuItem {
                visible: Probe.connected
                text: qsTr("Trennen")
                onClicked: Probe.disconnectAll()
            }
            MenuItem {
                visible: Probe.connected
                text: qsTr("Aufzeichnung löschen")
                onClicked: Probe.clear()
            }
            MenuItem {
                visible: Probe.connected
                text: Probe.running ? qsTr("Anhalten") : qsTr("Aufzeichnen")
                onClicked: Probe.running ? Probe.stop() : Probe.start()
            }
        }

        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge

            PageHeader { title: "ProperProbe"; description: qsTr("Pins im laufenden Betrieb beobachten") }

            StatusCard {}

            Grid {
                id: tiles
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                columns: page.isLandscape ? 4 : 2
                property real cell: width / columns

                Tile {
                    visible: !Probe.connected
                    width: tiles.cell
                    glyph: "⟳"; title: qsTr("J-Link")
                    subtitle: Probe.present ? qsTr("Verbinden und abtasten") : qsTr("Am USB-Anschluss anstecken")
                    accent: Look.green
                    enabled: Probe.state === "idle"
                    onClicked: Probe.connectJlink()
                }
                Tile {
                    visible: !Probe.connected
                    width: tiles.cell
                    glyph: "◈"; title: qsTr("Demo-Board")
                    subtitle: qsTr("Simulation, keine Hardware nötig")
                    enabled: Probe.state === "idle"
                    onClicked: Probe.openDemo()
                }
                Tile {
                    visible: Probe.connected
                    width: tiles.cell
                    glyph: "☰"; title: qsTr("Pins")
                    subtitle: qsTr("%1 mit Live-Pegel").arg(Probe.pins.total)
                    accent: Look.green
                    enabled: Probe.pins.total > 0
                    onClicked: pageStack.push(Qt.resolvedUrl("PinsPage.qml"))
                }
                Tile {
                    visible: Probe.connected
                    width: tiles.cell
                    glyph: "∿"; title: qsTr("Kurven")
                    subtitle: Probe.waveCount > 0 ? qsTr("%1 ausgewählt").arg(Probe.waveCount) : qsTr("Pins in der Liste wählen")
                    enabled: Probe.waveCount > 0
                    onClicked: pageStack.push(Qt.resolvedUrl("WavesPage.qml"))
                }
                Tile {
                    visible: Probe.connected
                    width: tiles.cell
                    glyph: "▦"; title: qsTr("Chip")
                    subtitle: qsTr("Pegel am Gehäuse")
                    accent: Look.orange
                    enabled: Probe.pins.total > 0
                    onClicked: pageStack.push(Qt.resolvedUrl("ChipPage.qml"))
                }
                Tile {
                    visible: Probe.connected
                    width: tiles.cell
                    glyph: "⇄"; title: qsTr("JTAG")
                    subtitle: qsTr("Verkehr zum Chip")
                    accent: Look.green
                    onClicked: pageStack.push(Qt.resolvedUrl("JtagPage.qml"))
                }
                Tile {
                    visible: Probe.connected
                    width: tiles.cell
                    glyph: "?"; title: qsTr("Abfragen")
                    subtitle: qsTr("Ausleseschutz und Speicher")
                    accent: Look.violet
                    onClicked: pageStack.push(Qt.resolvedUrl("QueryPage.qml"))
                }
                Tile {
                    visible: Probe.connected
                    width: tiles.cell
                    glyph: "⇅"; title: qsTr("I²C")
                    subtitle: qsTr("Mitschnitt beim Einschalten")
                    accent: Look.blue
                    enabled: Probe.pins.total > 0
                    onClicked: pageStack.push(Qt.resolvedUrl("BusPage.qml"))
                }
            }

            SectionHeader { visible: Probe.connected; text: qsTr("JTAG-Kette") }

            Repeater {
                model: Probe.devices
                Card {
                    id: chip
                    x: Theme.horizontalPageMargin
                    width: content.width - 2 * x
                    height: info.height + 2 * Theme.paddingLarge
                    accent: modelData.name ? Look.green : Look.grey

                    Column {
                        id: info
                        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.paddingLarge }
                        Label {
                            width: parent.width
                            text: index + "  ·  " + (modelData.name || (modelData.debugPort ? qsTr("ARM-Debug-Anschluss") : qsTr("Ohne BSDL-Datei")))
                            font.bold: true
                            truncationMode: TruncationMode.Fade
                        }
                        Label {
                            text: modelData.idcode + (modelData.irLength > 0 ? "  ·  IR " + modelData.irLength : "")
                                  + (modelData.package ? "  ·  " + modelData.package : "")
                            color: Theme.secondaryColor
                            font.pixelSize: Theme.fontSizeExtraSmall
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
                                onClicked: pageStack.push(Qt.resolvedUrl("ChipPage.qml"), { device: index })
                            }
                            Pill {
                                visible: !Probe.demo && !modelData.debugPort
                                text: qsTr("BSDL-Datei")
                                enabled: !Probe.running // another file discards the recording
                                accent: Look.blue
                                onClicked: pageStack.push(Qt.resolvedUrl("BsdlPage.qml"), { device: index })
                            }
                        }
                        Label {
                            visible: Probe.running && !Probe.demo && !modelData.debugPort
                            text: qsTr("BSDL-Datei wechseln: zuerst anhalten")
                            color: Theme.secondaryColor
                            font.pixelSize: Theme.fontSizeTiny
                        }
                    }
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
