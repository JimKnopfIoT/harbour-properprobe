import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    allowedOrientations: Orientation.All

    SpaceBackground {}

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height

        Column {
            id: content
            width: parent.width
            PageHeader { title: qsTr("Einstellungen") }
            ComboBox {
                label: qsTr("Sprache")
                currentIndex: Math.max(0, ["", "de", "en"].indexOf(phone.savedLanguage()))
                menu: ContextMenu {
                    MenuItem { text: qsTr("Wie das System") }
                    MenuItem { text: "Deutsch" }
                    MenuItem { text: "English" }
                }
                onCurrentIndexChanged: {
                    var code = ["", "de", "en"][currentIndex]
                    if (code === phone.savedLanguage())
                        return
                    var before = phone.language
                    phone.chooseLanguage(code)
                    if (before !== phone.language)
                        renew.start()
                }
                // Qt 5.6 cannot translate open pages again, so they are built anew.
                Timer {
                    id: renew
                    interval: 400 // the menu closes first
                    onTriggered: pageStack.replaceAbove(null, Qt.resolvedUrl("MainPage.qml"))
                }
            }
            ComboBox {
                property var values: [100, 500, 1000, 2000, 4000, 10000]
                label: qsTr("JTAG-Takt")
                description: qsTr("Gilt ab der nächsten Verbindung. Bei Störungen verringern.")
                currentIndex: Math.max(0, values.indexOf(phone.frequency))
                menu: ContextMenu {
                    MenuItem { text: "100 kHz" }
                    MenuItem { text: "500 kHz" }
                    MenuItem { text: "1 MHz" }
                    MenuItem { text: "2 MHz" }
                    MenuItem { text: "4 MHz" }
                    MenuItem { text: "10 MHz" }
                }
                onCurrentIndexChanged: if (values[currentIndex] !== phone.frequency) phone.frequency = values[currentIndex]
            }
            TextSwitch {
                text: qsTr("Signale erkennen")
                description: qsTr("Misst aktive Pins zwischendurch kurz im Schnelltakt und zeigt dahinter Takt, UART oder I²C. Die Aufzeichnung hat dabei kurze Lücken.")
                automaticCheck: false
                checked: session.surveying
                onClicked: session.surveying = !checked
            }
            SectionHeader { text: qsTr("Über") }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeSmall
                text: "ProperProbe " + Qt.application.version + "\n"
                      + qsTr("Liest nur mit, solange der rote Bereich nicht benutzt wird: Der Chip läuft weiter, kein Pin wird verändert.") + "\n\n"
                      + "GPL-3.0-or-later  ·  libjaylink (LGPL-2.1-or-later)  ·  libftdi (LGPL-2.1-only)"
            }
        }
    }
}
