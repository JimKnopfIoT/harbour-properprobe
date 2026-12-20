import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

Card {
    id: root
    accent: Look.state(Probe.state, Probe.present)
    x: Theme.horizontalPageMargin
    width: parent.width - 2 * x
    height: Math.max(orb.height, texts.height) + 2 * Theme.paddingLarge

    Orb {
        id: orb
        anchors { left: parent.left; leftMargin: Theme.paddingLarge; verticalCenter: parent.verticalCenter }
        accent: root.accent
        active: Probe.state === "running"
    }
    Column {
        id: texts
        anchors { left: orb.right; right: parent.right; margins: Theme.paddingLarge; verticalCenter: parent.verticalCenter }
        Label {
            text: Probe.state === "running" ? qsTr("VERBUNDEN")
                : Probe.state === "lost" ? qsTr("KEINE VERBINDUNG ZUM BOARD")
                : Probe.state === "unplugged" ? qsTr("J-LINK GETRENNT")
                : Probe.state === "busy" ? qsTr("SUCHE …")
                : Probe.state === "ready" ? qsTr("ANGEHALTEN")
                : Probe.present ? qsTr("J-LINK BEREIT") : qsTr("KEIN J-LINK")
            width: parent.width
            color: root.accent
            font { pixelSize: Theme.fontSizeSmall; bold: true }
            truncationMode: TruncationMode.Fade
        }
        Label {
            width: parent.width
            text: Probe.status
            wrapMode: Text.Wrap
            color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
        }
        Label {
            visible: Probe.connected
            text: qsTr("%1 Abtastungen/s  ·  %2 s").arg(Math.round(Probe.rate)).arg(Probe.seconds.toFixed(1))
            color: Theme.secondaryHighlightColor
            font.pixelSize: Theme.fontSizeExtraSmall
        }
    }
}
