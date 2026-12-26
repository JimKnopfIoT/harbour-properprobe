import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Talks to the board over the UART that the JTAGulator has found.
Page {
    id: page
    readonly property var s: session.pinSearch
    property int result: 0
    allowedOrientations: Orientation.All
    Component.onCompleted: s.openTerminal(result)
    Component.onDestruction: s.cancel()

    Connections {
        target: page.s
        onReceived: {
            var all = log.text + text
            log.text = all.length > 20000 ? all.slice(-15000) : all
            if (view.atEnd) view.scrollToBottom()
        }
    }

    SpaceBackground {}

    PageHeader { id: head; title: "Terminal"; description: page.s.terminal ? qsTr("offen") : page.s.message || qsTr("geschlossen") }
    SilicaFlickable {
        id: view
        readonly property bool atEnd: contentY > contentHeight - height - 4 * Theme.fontSizeSmall
        anchors { top: head.bottom; bottom: tools.top; left: parent.left; right: parent.right }
        clip: true
        contentHeight: log.height
        Label {
            id: log
            x: Theme.paddingMedium
            width: parent.width - 2 * x
            wrapMode: Text.WrapAnywhere
            textFormat: Text.PlainText
            font { family: "monospace"; pixelSize: Theme.fontSizeExtraSmall }
        }
        VerticalScrollDecorator {}
    }
    Column {
        id: tools
        anchors.bottom: parent.bottom
        width: parent.width
        enabled: page.s.terminal
        TextField {
            id: input
            width: parent.width
            placeholderText: qsTr("Eingabe, mit Enter senden"); label: placeholderText
            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            EnterKey.onClicked: { page.s.send(text + ["\r", "\n", "\r\n"][ending.mode]); text = "" }
        }
        Row {
            x: Theme.horizontalPageMargin
            spacing: Theme.paddingMedium
            Pill {
                id: ending
                property int mode: 0
                accent: Look.blue; text: qsTr("Zeilenende: %1").arg(["CR", "LF", "CR LF"][mode])
                onClicked: mode = (mode + 1) % 3
            }
            Pill { text: qsTr("Löschen"); accent: Look.orange; onClicked: log.text = "" }
        }
        Item { width: 1; height: Theme.paddingMedium }
    }
}
