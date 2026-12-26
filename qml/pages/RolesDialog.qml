import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Reading what the pins are used for needs the debug port.
Dialog {
    allowedOrientations: Orientation.All
    canAccept: understood.checked
    onAccepted: session.roles.start()
    SpaceBackground {}
    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge
        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingLarge
            DialogHeader { title: qsTr("Pin-Funktionen auslesen"); acceptText: qsTr("Auslesen") }
            Note {
                color: Theme.primaryColor; font.pixelSize: Theme.fontSizeSmall
                text: qsTr("ProperProbe liest über den Debug-Port, wie das Programm jeden Pin eingestellt hat und ob UART, SPI, I²C, Timer oder Wandler dahinter eingeschaltet sind. Der Prozessor läuft weiter, geschrieben wird nichts.")
            }
            Note { text: qsTr("• Während der Aufzeichnung wird das wiederholt. Board aus- und einschalten zeigt, wie die Pins beim Start benutzt werden; Cursor A in den Kurven wählt den Zeitpunkt.\n• Die Aufzeichnung bekommt dadurch kurze Lücken, und sehr kurze Wechsel können fehlen.\n• Ist der Ausleseschutz (RDP) aktiv, kann schon der erste Zugriff das Programm im Gerät bis zum Aus- und Einschalten hängen lassen. Heizungen, Motoren und Ähnliches vorher abklemmen.") }
            RiskSwitch { id: understood; x: Theme.horizontalPageMargin; width: parent.width - 2 * x; text: qsTr("Verstanden, das Gerät verträgt das") }
        }
        VerticalScrollDecorator {}
    }
}
