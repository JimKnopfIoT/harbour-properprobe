import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

Card {
    id: root
    accent: session.danger.active ? Look.red : Look.state(session.busy ? "busy" : session.state, phone.present)
    x: Theme.horizontalPageMargin
    width: parent.width - 2 * x
    height: Math.max(orb.height, texts.height) + 2 * Theme.paddingLarge

    Orb {
        id: orb
        anchors { left: parent.left; leftMargin: Theme.paddingLarge; verticalCenter: parent.verticalCenter }
        accent: root.accent
        active: session.state === "running"
    }
    Column {
        id: texts
        anchors { left: orb.right; right: parent.right; margins: Theme.paddingLarge; verticalCenter: parent.verticalCenter }
        Label {
            text: session.danger.active ? session.danger.stateName
                : session.busy ? qsTr("BITTE WARTEN …")
                : session.state === "running" ? qsTr("VERBUNDEN")
                : session.state === "lost" ? qsTr("KEINE VERBINDUNG ZUM BOARD")
                : session.state === "unplugged" ? qsTr("ADAPTER ABGEZOGEN")
                : session.state === "ready" ? qsTr("ANGEHALTEN")
                : phone.present ? qsTr("ADAPTER BEREIT") : qsTr("KEIN ADAPTER")
            width: parent.width
            color: root.accent
            font { pixelSize: Theme.fontSizeSmall; bold: true }
            truncationMode: TruncationMode.Fade
        }
        Label {
            width: parent.width
            text: session.status
            visible: text.length > 0
            wrapMode: Text.Wrap
            color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
        }
        Label {
            visible: session.state !== "idle"
            width: parent.width
            truncationMode: TruncationMode.Fade
            text: session.adapterName + "  ·  " + qsTr("%1 Bilder/s  ·  %2 s").arg(Math.round(session.rate)).arg((session.endTime - session.beginTime).toFixed(1))
            color: Theme.secondaryHighlightColor
            font.pixelSize: Theme.fontSizeExtraSmall
        }
    }
}
