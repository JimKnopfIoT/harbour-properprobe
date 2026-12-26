import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// EXTEST takes the pins away from the chip: only after a warning.
Dialog {
    property int device: 0
    allowedOrientations: Orientation.All
    canAccept: understood.checked
    onAccepted: session.setInstruction(device, "EXTEST")
    Rectangle { anchors.fill: parent; color: "#2a1115" }
    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge
        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge
            DialogHeader { acceptText: qsTr("Pins übernehmen") }
            HazardStripe {}
            Note { text: qsTr("Chip %1 soll seine Pins treiben (EXTEST)").arg(device); color: Look.red; font.pixelSize: Theme.fontSizeLarge }
            Note {
                color: Theme.primaryColor; font.pixelSize: Theme.fontSizeSmall
                text: qsTr("Dann bestimmt ProperProbe <b>alle</b> Pins dieses Chips, nicht mehr sein Programm. Die Ausgänge behalten zuerst den Wert, den sie gerade haben; danach lassen sie sich einzeln, als Bus oder mit den sicheren Werten aus der BSDL-Datei setzen.")
            }
            Note { text: qsTr("• Der Chip reagiert nicht mehr auf seine Eingänge, die Schaltung bleibt im jetzigen Zustand stehen.\n• Ein Ausgang, der gegen einen anderen treibt, kann Bauteile zerstören. Vorher den Schaltplan prüfen.\n• Heizungen, Motoren, Netzteile und Ähnliches vorher abklemmen.\n• Schnelles Abtasten, Signalerkennung, I²C-Mitschnitt und Abfragen sind solange gesperrt.\n• Zurück: Beobachten wählen, JTAG-Reset, Trennen oder Board aus- und einschalten.") }
            RiskSwitch { id: understood; x: Theme.horizontalPageMargin; width: parent.width - 2 * x; text: qsTr("Verstanden, die Schaltung verträgt das") }
        }
        VerticalScrollDecorator {}
    }
}
