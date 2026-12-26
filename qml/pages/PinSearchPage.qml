import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// The JTAGulator or a Pico with blueTag: finds the pins of an unknown board.
// After that the board is used with it or with a faster adapter.
Page {
    id: root
    readonly property var s: session.pinSearch
    property string port: "sim"
    property bool husky: false
    property string kind: "jtag"
    readonly property bool pico: s.isBlueTag(port)
    onPicoChanged: {
        if (!pico) return
        if (kind === "bypass") kind = "jtag"
        if (Number(last.text) > 15) last.text = "15"
    }
    readonly property int needed: kind === "uart" ? 1 : kind === "swd" ? 2 : pico || kind === "bypass" ? 4 : 3
    readonly property bool found: s.done && s.results.length > 0
    readonly property bool reported: s.busy || s.done || s.message.length > 0 // something stands above the settings
    readonly property bool connected: session.state !== "idle"
    readonly property int from: pico ? 0 : Number(first.text)
    readonly property int to: Number(last.text)
    allowedOrientations: Orientation.All
    backNavigation: !s.busy
    onConnectedChanged: if (connected) pageStack.pop()
    Component.onCompleted: {
        s.refresh()
        if (startPin.length === 0) return
        // For pictures: straight to a search on the simulated board
        port = "sim"
        if (startPin.indexOf("pico") === 0) { // a real one
            port = s.ports[0].path; last.text = "7"
            if (startPin === "pico") return
            kind = startPin.slice(5)
            return begin()
        }
        kind = startPin
        if (kind === "bypass") { first.text = "2"; last.text = "13" }
        if (kind === "uart") { first.text = "16"; last.text = "19" }
        begin()
    }
    function begin() { s.start(port, Number(volts.text.replace(",", ".")), from, to, kind) }

    SpaceBackground {}

    SilicaFlickable {
        id: view
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge
        PullDownMenu {
            enabled: !root.s.busy
            MenuItem { visible: !root.pico; text: qsTr("Firmware …"); onClicked: pageStack.push(Qt.resolvedUrl("FirmwarePage.qml")) }
            MenuItem { text: qsTr("Anschlüsse neu suchen"); onClicked: root.s.refresh() }
        }
        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge
            PageHeader { title: root.pico ? "Raspberry Pi Pico" : "JTAGulator"; description: root.s.firmware ? "Firmware " + root.s.firmware : qsTr("Pins suchen") }

            Section {
                visible: root.reported
                accent: root.s.busy ? Look.blue : root.found ? Look.green : Look.orange
                Label {
                    text: root.s.busy ? qsTr("SUCHE LÄUFT") : root.found ? qsTr("GEFUNDEN") : qsTr("NICHTS GEFUNDEN")
                    color: parent.parent.accent
                    font.bold: true
                }
                Label {
                    visible: text.length > 0
                    width: parent.width; wrapMode: Text.Wrap
                    text: root.s.busy ? root.s.step + (root.s.progress > 0 ? "  " + Math.round(root.s.progress * 100) + " %" : "") : root.s.message
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeSmall
                }
                Rectangle { visible: root.s.busy; width: parent.width * root.s.progress; height: Theme.paddingSmall / 2; color: Look.blue }
                Pill { visible: root.s.busy; text: qsTr("Abbrechen"); accent: Look.orange; onClicked: root.s.cancel() }
            }
            Note {
                visible: root.s.kind === "swd" && !root.s.busy && (root.s.done || root.s.message.length > 0)
                color: Look.orange; font.pixelSize: Theme.fontSizeSmall
                text: qsTr("Board jetzt einmal stromlos machen, bevor du JTAG benutzt.")
            }

            Section {
                visible: root.s.done && root.s.results.length === 0
                accent: Look.orange
                Label { text: root.s.kind === "uart" ? qsTr("Kein UART gefunden") : root.s.kind === "swd" ? qsTr("Kein SWD gefunden") : qsTr("Kein JTAG gefunden"); font.bold: true }
                Note {
                    x: 0
                    text: root.s.kind === "uart" ? qsTr("• Ist das Board eingeschaltet, GND verbunden und der Pegel richtig?\n• Meldet sich das Board nur beim Start, während der Suche aus- und einschalten.\n• Kurze Meldungen verpasst der JTAGulator leicht: noch einmal suchen oder einen Kanal mit kleinerer Nummer nehmen.")
                          : qsTr("• Ist das Board eingeschaltet, GND verbunden und der Pegel richtig?\n• Hält ein Reset den Chip fest, oder ist der Anschluss abgeschaltet?\n• Auch die anderen Sucharten versuchen, nach SWD erst das Board stromlos machen.\n• Lange Drähte stören den Takt: kürzere nehmen und noch einmal versuchen.")
                }
            }

            Repeater {
                model: root.s.results
                Section {
                    id: result
                    readonly property var m: modelData
                    readonly property int number: index
                    readonly property bool swd: m.swclk !== undefined
                    readonly property bool uart: m.txd !== undefined
                    readonly property bool jtag: !swd && !uart
                    accent: m.reliable ? Look.green : Look.orange
                    Label {
                        width: parent.width; wrapMode: Text.Wrap
                        text: (result.uart ? qsTr("UART gefunden") : result.swd ? qsTr("SWD gefunden") : qsTr("JTAG gefunden")) + (result.m.reliable ? "" : qsTr(", aber die Verbindung ist gestört"))
                        color: result.accent; font { pixelSize: Theme.fontSizeLarge; bold: true }
                    }
                    Repeater {
                        model: result.m.ids || []
                        Label {
                            width: result.width - 2 * Theme.paddingLarge; wrapMode: Text.Wrap
                            font.pixelSize: Theme.fontSizeSmall
                            text: qsTr("Chip %1").arg(index) + "  ·  " + modelData.id + "  ·  " + modelData.text + "\n"
                                  + qsTr("%1 von %2 Messungen gleich").arg(modelData.votes).arg(result.m.reads)
                        }
                    }
                    Label {
                        visible: !!result.m.chips
                        width: parent.width; wrapMode: Text.Wrap
                        font.pixelSize: Theme.fontSizeSmall
                        text: qsTr("%1 Chips ohne Kennung, %2 von %3 Tests bestanden").arg(result.m.chips || 0).arg(result.m.passed || 0).arg(result.m.reads || 0)
                    }
                    Note {
                        x: 0
                        visible: !result.uart && !result.m.reliable
                        text: qsTr("Die Kennung kommt nicht jedes Mal gleich an, meist sind die Drähte zu lang oder TDO stört den Takt. Die Belegung stimmt trotzdem fast immer. Kürzere Drähte nehmen, TCK von TDO fernhalten, dann neu suchen.")
                    }
                    Label {
                        visible: result.uart
                        width: parent.width; wrapMode: Text.Wrap
                        font.pixelSize: Theme.fontSizeSmall
                        text: qsTr("%1 Baud, 8N1").arg(result.m.baud || 0) + (result.m.rxd < 0 ? "  ·  " + qsTr("keine Leitung gefunden, auf der das Board antwortet") : "")
                    }
                    Label {
                        visible: result.uart && text.length > 0
                        width: parent.width; wrapMode: Text.WrapAnywhere; maximumLineCount: 4
                        textFormat: Text.PlainText; text: result.m.sample || ""
                        color: Theme.secondaryColor; font { pixelSize: Theme.fontSizeExtraSmall; family: "monospace" }
                    }
                    Pill {
                        visible: result.uart && !!result.m.terminal
                        enabled: !root.s.busy
                        text: qsTr("Terminal öffnen")
                        onClicked: pageStack.push(Qt.resolvedUrl("TerminalPage.qml"), { result: result.number })
                    }
                    Pill {
                        visible: result.jtag && result.m.tdi >= 0
                        enabled: !root.s.busy && !session.busy
                        text: root.pico ? qsTr("Mit dem Pico verbinden") : qsTr("Mit dem JTAGulator verbinden")
                        onClicked: root.port === "sim" ? session.openDemo() : session.openAdapter(root.s.adapter(), root.s.address(result.number), 0)
                    }
                    Note { x: 0; visible: result.jtag && result.m.tdi >= 0; text: root.pico ? qsTr("ohne Umstecken, etwa 800 Bilder/s, dauert 7 Sekunden") : qsTr("sofort und ohne Umstecken, aber nur etwa 20 Bilder/s") }
                    Label {
                        visible: !root.pico
                        width: parent.width; wrapMode: Text.Wrap; font.bold: true
                        text: result.uart ? qsTr("Oder mit einem eigenen Adapter") : result.swd ? qsTr("Umstecken") : qsTr("Oder umstecken auf einen schnelleren Adapter")
                    }
                    Flow {
                        visible: result.jtag && !root.pico
                        width: parent.width
                        spacing: Theme.paddingMedium
                        Pill { text: "Olimex / J-Link"; active: !root.husky; onClicked: root.husky = false }
                        Pill { text: "ChipWhisperer Husky"; active: root.husky; onClicked: root.husky = true }
                    }
                    PicoPicture { visible: root.pico; upright: root.isPortrait; width: parent.width; pins: result.m; swd: result.swd; uart: result.uart }
                    Wiring { visible: !root.pico; width: parent.width; pins: result.m; swd: result.swd; uart: result.uart; husky: root.husky && result.jtag; level: volts.text }
                    Note { x: 0; visible: result.jtag && result.m.tdi < 0; color: Look.orange; text: qsTr("TDI wurde nicht gefunden. Zum Beobachten der Pins wird es gebraucht.") }
                    Note { x: 0; visible: !result.uart && !root.pico; text: qsTr("Blick von oben auf die Stifte, Kerbe oben, Stift 1 rechts oben. Die Buchse am Flachbandkabel ist von vorn gesehen spiegelverkehrt. VADJ bleibt frei.") }
                    Note {
                        x: 0; visible: !root.pico || !result.jtag
                        text: result.uart ? qsTr("TXD und RXD sind aus Sicht des Boards benannt: Sein TXD kommt an RX des Adapters. Der Adapter muss den Pegel des Boards haben.")
                            : result.swd ? qsTr("ProperProbe selbst arbeitet nur mit JTAG, für SWD zum Beispiel OpenOCD nehmen. Oft sind es dieselben Leitungen: SWCLK ist TCK, SWDIO ist TMS.")
                            : root.husky ? qsTr("Der Husky arbeitet mit 3,3 V. Er braucht die Datei bitstream.bit aus der ChipWhisperer-Software 7 in Dokumente oder Downloads.")
                                         : qsTr("Vorher prüfen, ob der Adapter den Pegel des Boards verträgt.")
                    }
                }
            }

            Column {
                width: parent.width
                enabled: !root.s.busy
                opacity: enabled ? 1 : 0.4
                SectionHeader { visible: root.reported; text: qsTr("Pins suchen") }
                Flow {
                    x: Theme.horizontalPageMargin; width: parent.width - 2 * x
                    spacing: Theme.paddingMedium
                    Repeater {
                        model: root.s.ports
                        Pill { text: modelData.name; active: root.port === modelData.path; accent: active ? Look.green : Look.blue; onClicked: root.port = modelData.path }
                    }
                }
                ComboBox {
                    readonly property var kinds: ["jtag", "uart", "swd", "bypass"]
                    label: qsTr("Suche nach")
                    currentIndex: kinds.indexOf(root.kind)
                    menu: ContextMenu {
                        MenuItem { text: "JTAG"; onClicked: root.kind = "jtag" }
                        MenuItem { text: "UART"; onClicked: root.kind = "uart" }
                        MenuItem { text: "SWD"; onClicked: root.kind = "swd" }
                        MenuItem { visible: !root.pico; text: qsTr("JTAG ohne Kennung"); onClicked: root.kind = "bypass" }
                    }
                }
                Note {
                    id: kindNote
                    visible: root.kind !== "jtag" && !root.pico
                    text: root.kind === "bypass" ? qsTr("Findet auch Chips, die keine Kennung liefern, dauert aber viel länger. Wähle so wenige Kanäle wie möglich. Dauer für diese Kanäle: %1").arg(root.s.bypassTime(root.from, root.to))
                        : root.kind === "uart" ? qsTr("Lauscht bis zu 30 Sekunden auf den gewählten Kanälen. Viele Boards melden sich nur beim Einschalten: dann nach dem Start der Suche einmal aus- und einschalten. Ein Programm, das nur im RAM liegt, geht dabei verloren.")
                                               : qsTr("Zuerst nach JTAG suchen: Die SWD-Suche schaltet viele Chips um, sie antworten dann erst nach dem Aus- und Einschalten wieder auf JTAG.") + (root.pico ? "" : " " + qsTr("Bis Revision B findet der JTAGulator SWD oft nicht, weil er 1 kΩ in jeder Leitung hat."))
                }
                Item { visible: !root.pico; width: 1; height: Theme.paddingMedium }
                Note { visible: root.pico; color: Look.orange; text: qsTr("Der Pico arbeitet nur mit 3,3 V und hat keine Schutzschaltung. Nie an Leitungen mit 5 V anschließen.") }
                TextField {
                    id: volts
                    visible: !root.pico
                    width: parent.width
                    text: "3.3"
                    label: qsTr("Pegel des Boards in Volt, 1,4 bis 3,3"); placeholderText: label
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    validator: RegExpValidator { regExp: /1[.,][4-9]|2([.,]\d)?|3([.,][0-3])?/ }
                    EnterKey.iconSource: "image://theme/icon-m-enter-close"
                    EnterKey.onClicked: focus = false
                }
                Row {
                    width: parent.width
                    TextField {
                        id: first
                        visible: !root.pico
                        width: parent.width / 2; text: "0"; label: qsTr("Erster Kanal"); placeholderText: label
                        inputMethodHints: Qt.ImhDigitsOnly; validator: IntValidator { bottom: 0; top: 23 }
                    }
                    TextField {
                        id: last
                        width: root.pico ? parent.width : parent.width / 2; text: "23"; label: root.pico ? qsTr("Letzter Kanal, 0 bis 15, es beginnt immer bei GP0") : qsTr("Letzter Kanal"); placeholderText: label
                        inputMethodHints: Qt.ImhDigitsOnly; validator: IntValidator { bottom: 0; top: 23 }
                    }
                }
                PicoPicture {
                    // Upright it is half again as high as wide, and should fit on the page.
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 2 * Theme.horizontalPageMargin, upright ? 0.41 * root.height : root.width)
                    visible: root.pico && root.s.results.length === 0
                    upright: root.isPortrait
                    channels: root.to + 1
                }
                Wiring {
                    x: Theme.horizontalPageMargin; width: parent.width - 2 * x
                    visible: !root.pico && root.s.results.length === 0
                    plug: false; first: root.from; last: root.to
                }
                Note { visible: root.pico && root.kind !== "jtag"; text: kindNote.text }
                Note {
                    visible: root.s.results.length === 0
                    text: root.pico ? qsTr("• Blau umrandet: die Kanäle, auf denen gesucht wird. Mit GP0 anfangen und keinen auslassen, dann geht es am schnellsten.\n• GND mit GND des Boards verbinden, 3V3 und VBUS frei lassen.\n• Kurze, einzelne Drähte nehmen.")
                        : qsTr("• Blau umrandet: die Kanäle, auf denen gesucht wird. An die unbekannten Punkte damit, vorher deren Spannung messen.\n• GND mit GND des Boards verbinden, VADJ frei lassen.\n• Kurze, einzelne Drähte mit Abstand zueinander, möglichst auf weit entfernten Kanälen.")
                }
                Item { width: 1; height: Theme.paddingLarge }
                HazardStripe {}
                Item { width: 1; height: Theme.paddingMedium }
                RiskSwitch {
                    id: understood
                    x: Theme.horizontalPageMargin; width: parent.width - 2 * x
                    text: qsTr("Die Suche legt Signale an die gewählten Kanäle, das Board verträgt das")
                }
                RiskButton {
                    x: Theme.horizontalPageMargin
                    text: qsTr("Suche starten")
                    enabled: understood.checked && volts.acceptableInput && first.acceptableInput && last.acceptableInput
                             && root.to - root.from + 1 >= root.needed && (!root.pico || root.to < 16) && !root.s.busy
                    onClicked: { root.begin(); view.contentY = 0 }
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
