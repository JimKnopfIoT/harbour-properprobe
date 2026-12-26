import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Asks for the name of a new file in the documents folder.
Dialog {
    id: root
    property string title: qsTr("Projekt speichern")
    property string name: phone.freshName("board")
    property string ending: ".pprobe"
    property var save // called with the URL, returns what to tell the user
    readonly property url target: phone.newFile(field.text, ending)
    readonly property bool taken: canAccept && phone.exists(target)
    allowedOrientations: Orientation.All
    canAccept: field.text.trim().length > 0
    onAccepted: if (save) Notices.show(save(target), Notice.Long, Notice.Center)
    Component.onCompleted: { field.text = name; field.forceActiveFocus(); field.selectAll() }

    SpaceBackground {}
    Column {
        width: parent.width
        DialogHeader { title: root.title; acceptText: root.taken ? qsTr("Überschreiben") : qsTr("Speichern") }
        TextField {
            id: field
            width: parent.width
            label: qsTr("Dateiname"); placeholderText: label
            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            EnterKey.enabled: root.canAccept
            EnterKey.iconSource: "image://theme/icon-m-enter-accept"
            EnterKey.onClicked: root.accept()
        }
        Note { text: qsTr("Wird im Ordner Dokumente als %1-Datei gespeichert.").arg(root.ending) }
        Item { width: 1; height: Theme.paddingMedium }
        Note { visible: root.taken; color: Look.orange; text: qsTr("Diese Datei gibt es schon, sie wird ersetzt.") }
    }
}
