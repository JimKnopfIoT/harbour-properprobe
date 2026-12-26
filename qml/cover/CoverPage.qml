import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

CoverBackground {
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#232429" }
            GradientStop { position: 1; color: "#0d0e12" }
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: Theme.paddingMedium
        Orb {
            anchors.horizontalCenter: parent.horizontalCenter
            accent: Look.state(session.state, phone.present)
        }
        Label { anchors.horizontalCenter: parent.horizontalCenter; text: "ProperProbe"; font.bold: true }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: session.state !== "idle" ? Math.round(session.rate) + " /s" : phone.present ? qsTr("Adapter bereit") : "–"
            color: Look.state(session.state, phone.present)
            font.pixelSize: Theme.fontSizeExtraSmall
        }
    }
}
