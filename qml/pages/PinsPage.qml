import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    allowedOrientations: Orientation.All

    SpaceBackground {}

    // Outside the list: a header with a text field loses the focus when the list changes.
    Column {
        id: head
        width: parent.width
        z: 1
        PageHeader { title: qsTr("Pins"); description: qsTr("%1 Pins").arg(list.count) }
        SearchField {
            id: search
            width: parent.width
            placeholderText: qsTr("Name, Pin oder *_OK | *RESET*")
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            onTextChanged: session.pins.text = text
            EnterKey.iconSource: "image://theme/icon-m-enter-close"
            EnterKey.onClicked: focus = false
        }
        Flow {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            spacing: Theme.paddingMedium
            Pill {
                text: qsTr("Nur aktive")
                active: session.pins.activeOnly
                onClicked: session.pins.activeOnly = !session.pins.activeOnly
            }
            Pill {
                text: qsTr("Alle als Kurven")
                accent: Look.orange
                enabled: session.pins.usable > 0
                onClicked: session.addWaves(session.pins.pinIndexes())
            }
            Pill {
                text: qsTr("Bus …")
                enabled: session.pins.usable >= 2 && session.pins.usable <= 64
                onClicked: pageStack.push(Qt.resolvedUrl("BusDialog.qml"), { all: session.pins.pinIndexes() })
            }
        }
        Item { width: 1; height: Theme.paddingSmall }
        Note { text: qsTr("Antippen: Kurve an oder aus  ·  lange drücken: mehr") }
    }

    Component.onDestruction: {
        session.pins.text = ""
        session.pins.activeOnly = false
    }

    SilicaListView {
        id: list
        anchors { top: head.bottom; topMargin: Theme.paddingMedium; bottom: foot.top; bottomMargin: Theme.paddingSmall; left: parent.left; right: parent.right }
        clip: true
        model: session.pins

        delegate: ListItem {
            id: row
            readonly property string level: model.inValue || model.outValue
            readonly property bool driven: model.outValue === "1" || model.outValue === "0"
            readonly property color accent: level === "–" || level === "?" ? Look.red : level !== "0" && level !== "1" ? Look.blue : driven ? Look.orange : Look.green
            readonly property int pin: model.pin
            readonly property string name: model.label
            readonly property int drivable: model.drivable
            width: list.width
            contentHeight: Theme.itemSizeSmall
            onClicked: if (!model.fixed) session.toggleWave(pin)
            menu: Component {
                ContextMenu {
                    MenuItem { text: qsTr("Benennen"); onClicked: pageStack.push(Qt.resolvedUrl("RenameDialog.qml"), { pin: row.pin, name: row.name }) }
                    MenuItem { visible: !model.fixed; text: model.watched ? qsTr("Nicht mehr beobachten") : qsTr("Groß beobachten"); onClicked: session.toggleWatch(row.pin) }
                    MenuItem { visible: !model.fixed; text: qsTr("Schnell abtasten und Daten zeigen"); onClicked: pageStack.push(Qt.resolvedUrl("LinePage.qml"), { pin: row.pin }) }
                    MenuItem { visible: row.drivable > 0; text: "⚠  " + qsTr("Pin setzen"); color: Look.red; onClicked: pageStack.push(Qt.resolvedUrl("DriveDialog.qml"), { pin: row.pin, label: row.name, canZ: row.drivable > 1 }) }
                }
            }

            Column {
                anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin; right: count.left
                          rightMargin: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                Label { width: parent.width; text: model.label; textFormat: Text.PlainText; color: model.fixed ? Theme.secondaryColor : Theme.primaryColor; truncationMode: TruncationMode.Fade }
                Label {
                    width: parent.width
                    text: model.device + "  ·  Pin " + (model.number || "?") + "  ·  "
                          + (model.finding ? model.finding : model.fixed ? qsTr("ohne Zelle, nicht sichtbar") : model.label === model.port ? model.type : model.port)
                          + (row.driven ? "  ·  " + qsTr("vom Chip getrieben") : "")
                    color: model.finding ? Look.violet : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeTiny
                    truncationMode: TruncationMode.Fade
                }
            }
            Label {
                id: count
                anchors { right: watch.left; rightMargin: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                text: model.changes > 0 ? model.changes + " ×" : ""
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeExtraSmall
            }
            Label {
                id: watch
                anchors { right: wave.left; rightMargin: visible ? Theme.paddingMedium : 0; verticalCenter: parent.verticalCenter }
                visible: model.watched
                width: visible ? implicitWidth : 0
                text: "◉"
                color: Look.orange
            }
            Rectangle { // switches the waveform on and off, like the rest of the row
                id: wave
                visible: !model.fixed
                anchors { right: chip.left; rightMargin: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                width: waveText.implicitWidth + 2 * Theme.paddingMedium; height: chip.height; radius: height / 2
                color: Look.tint(Look.violet, model.inWaves ? 0.35 : 0)
                border { width: 1; color: model.inWaves ? Look.violet : Look.grey }
                Label {
                    id: waveText
                    anchors.centerIn: parent
                    text: (model.inWaves ? "✓ " : "+ ") + "∿"
                    color: model.inWaves ? Look.violet : Theme.secondaryColor
                    font { pixelSize: Theme.fontSizeExtraSmall; bold: true }
                }
            }
            Rectangle {
                id: chip
                visible: !model.fixed
                anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                width: Math.max(Theme.itemSizeExtraSmall * 0.75, levelText.implicitWidth + 2 * Theme.paddingSmall); height: Theme.itemSizeExtraSmall * 0.52; radius: height / 2
                color: Look.tint(row.accent, row.level === "1" ? 0.85 : 0.12)
                border { width: 1; color: row.accent }
                Label {
                    id: levelText
                    anchors.centerIn: parent
                    text: row.level
                    color: row.level === "1" ? "#0d0e12" : row.accent
                    font { pixelSize: Theme.fontSizeExtraSmall; bold: true }
                }
            }
        }

        ViewPlaceholder {
            enabled: list.count === 0
            text: qsTr("Keine passenden Pins")
            hintText: session.pins.activeOnly ? qsTr("Hier stehen nur Pins, die sich geändert haben") : ""
        }
        VerticalScrollDecorator {}
    }

    Pill {
        id: foot
        anchors { bottom: parent.bottom; bottomMargin: Theme.paddingMedium }
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * x
        height: Theme.itemSizeSmall
        accent: Look.violet
        active: enabled
        enabled: session.waves.count > 0
        text: session.waves.count > 0 ? "∿  " + qsTr("%1 Kurven ansehen").arg(session.waves.count) : qsTr("Noch keine Kurven gewählt")
        onClicked: pageStack.push(Qt.resolvedUrl("WavesPage.qml"))
    }
}
