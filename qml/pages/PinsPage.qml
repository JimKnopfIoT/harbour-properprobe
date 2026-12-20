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
        PageHeader { title: qsTr("Pins"); description: list.count + " / " + Probe.pins.total }
        SearchField {
            id: search
            width: parent.width
            placeholderText: qsTr("Name, Pin oder *_OK | *RESET*")
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            onTextChanged: Probe.pins.text = text
            EnterKey.iconSource: "image://theme/icon-m-enter-close"
            EnterKey.onClicked: focus = false
        }
        Row {
            x: Theme.horizontalPageMargin
            spacing: Theme.paddingMedium
            Pill {
                text: qsTr("Nur aktive")
                active: Probe.pins.activeOnly
                onClicked: Probe.pins.activeOnly = !Probe.pins.activeOnly
            }
            Pill {
                text: qsTr("Kurven (%1)").arg(Probe.waveCount)
                accent: Look.orange
                enabled: Probe.waveCount > 0
                onClicked: pageStack.push(Qt.resolvedUrl("WavesPage.qml"))
            }
        }
    }

    Component.onDestruction: {
        Probe.pins.text = ""
        Probe.pins.activeOnly = false
    }

    SilicaListView {
        id: list
        anchors { top: head.bottom; topMargin: Theme.paddingMedium; bottom: parent.bottom; left: parent.left; right: parent.right }
        clip: true
        model: Probe.pins

        delegate: BackgroundItem {
            id: row
            width: list.width
            height: Theme.itemSizeSmall
            onClicked: Probe.toggleWave(model.entry)

            property color accent: model.level === "?" ? Look.red : model.level === "Z" ? Look.blue
                                                       : model.driven ? Look.orange : Look.green
            Column {
                anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin; right: count.left
                          rightMargin: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                Label { width: parent.width; text: model.name; truncationMode: TruncationMode.Fade }
                Label {
                    width: parent.width
                    text: model.detail + (model.driven ? "  ·  " + qsTr("vom Chip getrieben") : "")
                    color: model.found ? Look.violet : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeTiny
                    truncationMode: TruncationMode.Fade
                }
            }
            Label {
                id: count
                anchors { right: wave.left; rightMargin: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                text: model.changes > 0 ? model.changes + " ×" : ""
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeExtraSmall
            }
            Label {
                id: wave
                anchors { right: level.left; rightMargin: Theme.paddingMedium; verticalCenter: parent.verticalCenter }
                text: "∿"
                color: model.wave ? Look.violet : Look.grey
                font { pixelSize: Theme.fontSizeLarge; bold: model.wave }
            }
            Rectangle {
                id: level
                anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                width: Theme.itemSizeExtraSmall * 0.75; height: width * 0.7; radius: height / 2
                color: Look.tint(row.accent, model.level === "1" ? 0.85 : 0.12)
                border { width: 1; color: row.accent }
                Label {
                    anchors.centerIn: parent
                    text: model.level
                    color: model.level === "1" ? "#0d0e12" : row.accent
                    font { pixelSize: Theme.fontSizeExtraSmall; bold: true }
                }
            }
        }

        ViewPlaceholder {
            enabled: list.count === 0
            text: qsTr("Keine passenden Pins")
            hintText: Probe.pins.activeOnly ? qsTr("Hier stehen nur Pins, die sich geändert haben") : ""
        }
        VerticalScrollDecorator {}
    }
}
