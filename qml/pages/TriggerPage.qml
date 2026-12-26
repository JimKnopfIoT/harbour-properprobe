import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Records around a moment: how long before and after, and what is waited for.
Page {
    id: page
    readonly property bool waiting: session.triggerState === "armed" || session.triggerState === "fired"
    allowedOrientations: Orientation.All

    SpaceBackground {}

    SilicaListView {
        id: list
        anchors.fill: parent
        model: session.waves
        header: Column {
            width: list.width
            spacing: Theme.paddingMedium
            PageHeader { title: qsTr("Trigger") }
            Note { text: qsTr("Löst aus, wenn alle Pegel passen und mindestens eine der Flanken kommt, und behält nur die Zeit davor und danach. Die bisherige Aufzeichnung wird dabei verworfen.") }
            Repeater {
                model: 2
                TextField {
                    width: list.width
                    label: index ? qsTr("Sekunden nach dem Trigger") : qsTr("Sekunden vor dem Trigger")
                    placeholderText: label
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                    validator: RegExpValidator { regExp: /\d{1,4}([.,]\d{0,3})?/ }
                    text: String(index ? session.triggerAfter : session.triggerBefore)
                    EnterKey.iconSource: "image://theme/icon-m-enter-close"
                    EnterKey.onClicked: focus = false
                    onActiveFocusChanged: {
                        if (activeFocus || !acceptableInput) return
                        var s = Number(text.replace(",", "."))
                        if (index) session.triggerAfter = s; else session.triggerBefore = s
                    }
                }
            }
            Row {
                x: Theme.horizontalPageMargin
                Pill {
                    enabled: page.waiting || session.triggerUsable
                    text: page.waiting ? qsTr("Abbrechen") : qsTr("Auf den Trigger warten")
                    accent: Look.orange
                    onClicked: {
                        if (page.waiting) { session.stop(); return }
                        page.forceActiveFocus() // takes over the times
                        session.armTrigger()
                        pageStack.pop()
                    }
                }
            }
            Note { visible: !session.triggerUsable; text: qsTr("Noch keine Bedingung: in den Kurven einen Namen antippen.") }
            SectionHeader { text: qsTr("Bedingungen") }
        }
        delegate: Item {
            width: list.width
            height: visible ? Theme.itemSizeExtraSmall : 0
            visible: model.trigger > 0 || model.match.length > 0
            Label {
                x: Theme.horizontalPageMargin; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 2 * x
                truncationMode: TruncationMode.Fade
                text: model.label + "  " + (model.match ? "= " + model.match : ["", "↑", "↓", "↕", "= 1", "= 0"][model.trigger])
            }
        }
        VerticalScrollDecorator {}
    }
}
