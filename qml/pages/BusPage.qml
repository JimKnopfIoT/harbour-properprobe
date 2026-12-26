import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// I2C messages, also those right after the board is switched on.
Page {
    id: page
    readonly property var log: session.busLog
    readonly property bool idle: log.state === "idle"
    readonly property bool ready: idle && scl >= 0 && sda >= 0 && scl !== sda
    property int scl: -1
    property int sda: -1
    allowedOrientations: Orientation.All
    Component.onCompleted: { var s = session.suggestI2c(); scl = s.scl; sda = s.sda }
    Component.onDestruction: log.cancel()

    SpaceBackground {}

    SilicaListView {
        id: list
        anchors.fill: parent
        model: page.log.rows

        header: Column {
            width: list.width
            spacing: Theme.paddingMedium
            PageHeader { title: qsTr("I²C-Mitschnitt") }
            ValueButton {
                enabled: page.idle
                label: qsTr("Takt (SCL)"); value: session.pinLabel(page.scl) || qsTr("wählen")
                onClicked: pageStack.push(choice, { clock: true })
            }
            ValueButton {
                enabled: page.idle
                label: qsTr("Daten (SDA)"); value: session.pinLabel(page.sda) || qsTr("wählen")
                onClicked: pageStack.push(choice, { clock: false })
            }
            Flow {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                spacing: Theme.paddingMedium
                Pill { visible: page.idle; enabled: page.ready; text: qsTr("Beim Einschalten mitschneiden"); onClicked: page.log.start(page.scl, page.sda, true, 3, session.frequency) }
                Pill { visible: page.idle; enabled: page.ready; text: qsTr("Jetzt 3 s mitschneiden"); accent: Look.blue; onClicked: page.log.start(page.scl, page.sda, false, 3, session.frequency) }
                Pill { visible: !page.idle; text: qsTr("Abbrechen"); accent: Look.orange; onClicked: page.log.cancel() }
                Pill { visible: page.idle && list.count > 0; text: qsTr("In Dokumente speichern"); accent: Look.violet; onClicked: pageStack.push(Qt.resolvedUrl("SaveDialog.qml"), { title: qsTr("Mitschnitt speichern"), name: phone.freshName("i2c"), ending: ".txt",
                    save: function(file) { page.log.save(file); return page.log.message } }) }
            }
            Label {
                x: Theme.horizontalPageMargin; width: parent.width - 2 * x; wrapMode: Text.Wrap
                text: page.log.state === "off" ? qsTr("1. Gerät jetzt ausschalten")
                    : page.log.state === "on" ? qsTr("2. Gerät jetzt wieder einschalten")
                    : page.log.state === "recording" ? qsTr("Schneidet mit …") : page.log.message
                color: page.idle ? Theme.secondaryHighlightColor : Look.orange
                font.pixelSize: page.idle ? Theme.fontSizeSmall : Theme.fontSizeLarge
            }
            Label {
                x: Theme.horizontalPageMargin; width: parent.width - 2 * x; wrapMode: Text.Wrap
                text: qsTr("Über Boundary-Scan geht das nur langsam. Es reicht für I²C bis etwa 10 kHz, üblich sind 100 kHz.")
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeExtraSmall
            }
        }

        delegate: Column {
            x: Theme.horizontalPageMargin
            width: list.width - 2 * x
            Label {
                width: parent.width; wrapMode: Text.Wrap
                text: (modelData.time * 1000).toFixed(1) + " ms  ·  " + modelData.address + "  ·  " + modelData.action
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeExtraSmall
            }
            Label { width: parent.width; wrapMode: Text.Wrap; text: modelData.hex; font { family: "monospace"; pixelSize: Theme.fontSizeSmall } }
            Item { width: 1; height: Theme.paddingMedium }
        }
        VerticalScrollDecorator {}
    }

    Component {
        id: choice
        Page {
            id: chooser
            property bool clock
            SilicaListView {
                anchors.fill: parent
                header: PageHeader { title: chooser.clock ? qsTr("Takt (SCL)") : qsTr("Daten (SDA)") }
                model: session.pinLabels()
                delegate: ListItem {
                    contentHeight: Theme.itemSizeSmall
                    onClicked: { if (chooser.clock) page.scl = index; else page.sda = index; pageStack.pop() }
                    Label { x: Theme.horizontalPageMargin; anchors.verticalCenter: parent.verticalCenter; text: modelData; color: index === (chooser.clock ? page.scl : page.sda) ? Theme.highlightColor : Theme.primaryColor }
                    Label { anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter } text: session.pinFunction(index); color: Theme.secondaryColor; font.pixelSize: Theme.fontSizeExtraSmall }
                }
                VerticalScrollDecorator {}
            }
        }
    }
}
