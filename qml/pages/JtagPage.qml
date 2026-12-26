import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    property bool live: true
    property bool commands: false // one line per kind of command instead of every scan
    function read() { return commands ? session.jtagTrace() : session.jtagLive() }
    function coloured(entry) {
        if (!entry.parts) return entry.tdo
        var s = ""
        for (var i = 0; i < entry.parts.length; ++i) {
            var p = entry.parts[i]
            s += p.changed ? "<b><font color='" + Look.orange + "'>" + p.text + "</font></b>" : p.text
        }
        return s
    }
    onCommandsChanged: list.entries = read()
    allowedOrientations: Orientation.All

    SpaceBackground {}

    Timer {
        interval: 300
        repeat: true
        triggeredOnStart: true
        running: page.live && page.status === PageStatus.Active && Qt.application.active
        onTriggered: list.entries = page.read()
    }

    SilicaListView {
        id: list
        property var entries: []
        anchors.fill: parent
        model: entries.length // the rows stay, so that scrolling is possible while they change

        PullDownMenu {
            MenuItem { text: qsTr("Leeren"); onClicked: { session.clearTrace(); list.entries = page.read() } }
            MenuItem { text: qsTr("In Dokumente speichern"); onClicked: pageStack.push(Qt.resolvedUrl("SaveDialog.qml"), { title: qsTr("Mitschnitt speichern"), name: phone.freshName("jtag"), ending: ".txt",
                    save: function(file) { session.saveTrace(file); return session.status } }) }
            MenuItem { text: page.live ? qsTr("Anzeige anhalten") : qsTr("Live anzeigen"); onClicked: page.live = !page.live }
        }

        header: Column {
            width: list.width
            PageHeader {
                title: qsTr("JTAG")
                description: !page.live ? qsTr("Anzeige angehalten")
                           : session.running ? qsTr("Liest laufend, %1 Abfragen/s").arg(Math.round(session.rate)) : qsTr("Aufzeichnung angehalten")
            }
            Row {
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingMedium
                Pill { text: qsTr("Laufend"); active: !page.commands; onClicked: page.commands = false }
                Pill { text: qsTr("Befehle"); accent: Look.orange; active: page.commands; onClicked: page.commands = true }
                Pill { text: page.live ? "❚❚" : "▶"; accent: Look.blue; onClicked: page.live = !page.live }
            }
            Item { width: 1; height: Theme.paddingMedium }
        }

        delegate: BackgroundItem {
            id: row
            readonly property var entry: list.entries[index] || ({ kind: "", text: "", bits: 0, tdi: "", tdo: "", time: 0, count: 1, rate: 0 })
            property bool open: false
            property color accent: row.entry.kind === "IR" ? Look.orange : row.entry.kind === "DR" ? Look.green : Look.red
            width: list.width
            height: texts.height + 2 * Theme.paddingMedium
            onClicked: open = !open

            Rectangle {
                id: badge
                anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin; top: parent.top; topMargin: Theme.paddingMedium }
                width: Theme.itemSizeExtraSmall; height: Theme.fontSizeSmall * 1.5; radius: height / 2
                color: Look.tint(row.accent, 0.15)
                border { width: 1; color: row.accent }
                Label {
                    anchors.centerIn: parent
                    text: row.entry.kind; color: row.accent
                    font { pixelSize: Theme.fontSizeTiny; bold: true }
                }
            }
            Column {
                id: texts
                anchors { left: badge.right; right: parent.right; top: parent.top; margins: Theme.paddingMedium
                          rightMargin: Theme.horizontalPageMargin }
                Label {
                    width: parent.width
                    visible: text.length > 0
                    text: row.entry.text
                    color: row.entry.changed === false ? Theme.secondaryColor : Theme.primaryColor
                    font.pixelSize: Theme.fontSizeSmall
                    wrapMode: Text.Wrap
                }
                Label {
                    width: parent.width
                    text: row.entry.time.toFixed(4) + " s"
                          + (row.entry.bits > 0 ? "  ·  " + qsTr("%1 Bit").arg(row.entry.bits) : "")
                          + (row.entry.count > 1 ? "  ·  " + row.entry.count + " ×" : "")
                          + (row.entry.rate > 0 ? "  ·  " + Math.round(row.entry.rate) + " /s" : "")
                          + (row.entry.mark === "ok" ? "  ·  <font color='" + Look.green + "'>" + qsTr("Prüfmuster OK") + "</font>"
                             : row.entry.mark === "bad" ? "  ·  <font color='" + Look.red + "'>" + qsTr("Prüfmuster falsch") + "</font>" : "")
                    textFormat: Text.StyledText
                    color: Theme.secondaryHighlightColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                }
                Repeater {
                    model: row.entry.bits === 0 ? [] : page.commands || row.open ? ["tdi", "tdo"] : ["tdo"]
                    Label {
                        width: texts.width
                        text: modelData === "tdi" ? "TDI → " + row.entry.tdi : "TDO ← " + page.coloured(row.entry)
                        textFormat: Text.StyledText
                        color: Theme.secondaryColor
                        font { pixelSize: Theme.fontSizeTiny; family: "monospace" }
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: row.open ? 1000 : 1
                        elide: Text.ElideRight
                    }
                }
            }
        }
        ViewPlaceholder { enabled: list.count === 0; text: qsTr("Noch kein JTAG-Verkehr") }
        VerticalScrollDecorator {}
    }
}
