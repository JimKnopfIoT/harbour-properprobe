import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Dialog {
    property int pin: -1
    property string name
    allowedOrientations: Orientation.All
    onAccepted: session.rename(pin, field.text)
    Component.onCompleted: { field.forceActiveFocus(); field.selectAll() }
    SpaceBackground {}
    Column {
        width: parent.width
        DialogHeader { title: qsTr("Pin benennen"); acceptText: qsTr("Übernehmen") }
        TextField {
            id: field
            width: parent.width
            text: name
            label: qsTr("Leer = Name aus der BSDL-Datei"); placeholderText: label
            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            EnterKey.iconSource: "image://theme/icon-m-enter-accept"
            EnterKey.onClicked: accept()
        }
    }
}
