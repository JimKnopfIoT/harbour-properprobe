import QtQuick 2.6
import Sailfish.Silica 1.0
import ProperProbe 1.0
import "../components"

Page {
    id: page
    readonly property bool waiting: session.triggerState === "armed" || session.triggerState === "fired"
    allowedOrientations: Orientation.All

    property bool nothingChanged: false
    property bool live: startPin === "active" // also adds pins that change later
    property var added: ({})  // so that a removed waveform stays away
    function addChanged() {
        var changed = phone.changedPins(), fresh = []
        for (var i = 0; i < changed.length; ++i)
            if (!live || !added[changed[i]]) {
                added[changed[i]] = true
                fresh.push(changed[i])
            }
        nothingChanged = changed.length === 0
        if (fresh.length > 0)
            session.addWaves(fresh)
    }
    Component.onCompleted: if (live) addChanged()
    Timer {
        interval: 500; repeat: true
        running: page.live && session.running && page.status === PageStatus.Active
        onTriggered: page.addChanged()
    }

    function duration(s) {
        var a = Math.abs(s)
        return a < 0.001 ? (s * 1e6).toFixed(0) + " µs" : a < 1 ? (s * 1000).toFixed(3) + " ms" : s.toFixed(4) + " s"
    }

    SpaceBackground {}

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: height // only for the menu

        PullDownMenu {
            MenuItem { text: qsTr("Alle Kurven entfernen"); onClicked: session.clearWaves() }
            MenuItem { text: qsTr("Aufnahme exportieren (VCD)"); enabled: session.endTime > session.beginTime; onClicked: pageStack.push(Qt.resolvedUrl("SaveDialog.qml"), { title: qsTr("Aufnahme exportieren"), name: phone.freshName("waves"), ending: ".vcd",
                    save: function(file) { session.exportVcd(file); return session.status } }) }
            MenuItem { text: qsTr("Gehe zu Zeit"); onClicked: pageStack.push(timeDialog) }
            MenuItem { text: qsTr("Trigger einrichten"); onClicked: pageStack.push(Qt.resolvedUrl("TriggerPage.qml")) }
        }

        PageHeader {
            id: head
            title: qsTr("Kurven")
            description: wave.cursorA >= 0 && wave.cursorB >= 0 ? "B − A = " + page.duration(wave.cursorB - wave.cursorA)
                         : wave.cursorA >= 0 ? "A = " + wave.cursorA.toFixed(4) + " s"
                         : session.triggerState === "armed" ? qsTr("Wartet auf den Trigger …")
                         : session.triggerState === "fired" ? qsTr("Ausgelöst, zeichnet noch auf …")
                         : session.waves.count > 0 ? qsTr("Name antippen für mehr") : session.status
        }

        WaveItem {
            id: wave
            anchors { top: head.bottom; bottom: tools.top; left: parent.left; right: parent.right; margins: Theme.paddingMedium }
            probe: session
            fontSize: Theme.fontSizeTiny
            rowHeight: Theme.itemSizeExtraSmall * 1.15

            PinchArea {
                anchors.fill: parent
                onPinchUpdated: {
                    wave.zoom(pinch.previousScale / pinch.scale, pinch.center.x)
                    wave.pan(pinch.center.x - pinch.previousCenter.x, 0)
                }
                MouseArea {
                    anchors.fill: parent
                    preventStealing: true
                    property real lastX
                    property real lastY
                    property bool moved
                    property bool vertical
                    onPressed: { lastX = mouse.x; lastY = mouse.y; moved = false }
                    onPositionChanged: {
                        var dx = mouse.x - lastX, dy = mouse.y - lastY
                        if (!moved && Math.abs(dx) + Math.abs(dy) < Theme.startDragDistance)
                            return
                        // Up and down must not stop following the recording.
                        if (!moved) vertical = Math.abs(dy) > Math.abs(dx)
                        moved = true
                        wave.pan(vertical ? 0 : dx, vertical ? dy : 0)
                        lastX = mouse.x; lastY = mouse.y
                    }
                    onClicked: {
                        if (moved) return
                        var row = wave.nameAt(mouse.x, mouse.y)
                        if (row >= 0) pageStack.push(Qt.resolvedUrl("RowPage.qml"), { info: wave.rowInfo(row) })
                        else wave.placeCursor(mouse.x, mouse.y, false)
                    }
                    onPressAndHold: if (!moved) wave.placeCursor(mouse.x, mouse.y, true)
                }
            }
        }

        Column {
            anchors { verticalCenter: wave.verticalCenter; left: parent.left; right: parent.right }
            visible: session.waves.count === 0
            spacing: Theme.paddingLarge
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: page.live && session.running ? qsTr("Wartet, bis sich ein Pin ändert …") : qsTr("Welche Pins sollen Kurven bekommen?")
                color: Theme.secondaryColor
            }
            Pill {
                anchors.horizontalCenter: parent.horizontalCenter
                height: Theme.itemSizeSmall
                text: qsTr("Alle, die sich geändert haben")
                visible: !(page.live && session.running)
                onClicked: { page.live = false; page.addChanged() }
            }
            Pill {
                anchors.horizontalCenter: parent.horizontalCenter
                height: Theme.itemSizeSmall
                text: qsTr("Aus der Liste wählen"); accent: Look.violet
                onClicked: pageStack.replace(Qt.resolvedUrl("PinsPage.qml"))
            }
            Note {
                visible: page.nothingChanged && !(page.live && session.running)
                horizontalAlignment: Text.AlignHCenter
                color: Look.orange
                text: qsTr("Bisher hat sich kein Pin geändert.")
            }
        }

        Flow {
            id: tools
            anchors { bottom: parent.bottom; bottomMargin: Theme.paddingMedium }
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            spacing: Theme.paddingMedium
            Pill {
                text: session.running ? "❚❚  " + qsTr("Anhalten") : "●  " + qsTr("Aufzeichnen")
                accent: session.running ? Look.orange : Look.green
                onClicked: session.running ? session.stop() : session.start()
            }
            Pill { text: "−"; onClicked: wave.zoom(2, wave.width / 2) }
            Pill { text: "+"; onClicked: wave.zoom(0.5, wave.width / 2) }
            Pill { text: qsTr("Alles"); onClicked: wave.fit() }
            Pill { text: qsTr("Live"); active: wave.follow; onClicked: wave.follow = !wave.follow }
            Pill { text: "◀"; accent: Look.blue; onClicked: wave.jumpEdge(false) }
            Pill { text: "▶"; accent: Look.blue; onClicked: wave.jumpEdge(true) }
            Pill {
                visible: wave.cursorA >= 0 || wave.cursorB >= 0
                text: "A B ×"; accent: Look.blue
                onClicked: wave.clearCursors()
            }
            Pill {
                visible: page.waiting || session.triggerUsable
                text: page.waiting ? qsTr("Trigger ×") : qsTr("Trigger")
                accent: Look.orange
                active: page.waiting
                onClicked: page.waiting ? session.stop() : session.armTrigger()
            }
        }
    }

    Component {
        id: timeDialog
        Dialog {
            id: dialog
            // "1,5 ms" and the like; NaN if it cannot be read.
            function seconds(text) {
                var m = text.replace(",", ".").match(/^\s*(\d+(?:\.\d*)?|\.\d+)\s*(µs|us|ms|s)?\s*$/i)
                if (!m) return NaN
                var unit = (m[2] || "s").toLowerCase()
                return Number(m[1]) * (unit === "s" ? 1 : unit === "ms" ? 1e-3 : 1e-6)
            }
            allowedOrientations: Orientation.All
            canAccept: !isNaN(seconds(when.text)) || !isNaN(seconds(span.text))
            onAccepted: {
                if (seconds(span.text) > 0) wave.span = seconds(span.text)
                if (!isNaN(seconds(when.text))) wave.goTo(seconds(when.text))
            }
            SpaceBackground {}
            Column {
                width: parent.width
                DialogHeader { title: qsTr("Gehe zu Zeit"); acceptText: qsTr("Gehe zu") }
                TextField {
                    id: when
                    width: parent.width
                    label: qsTr("Zeit ab Beginn der Aufzeichnung"); placeholderText: qsTr("z. B. 2,5 s oder 120 ms")
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                }
                TextField {
                    id: span
                    width: parent.width
                    label: qsTr("Sichtbare Zeitspanne"); placeholderText: qsTr("Sichtbare Zeitspanne, z. B. 20 ms")
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                }
                Note { text: qsTr("Setzt Cursor A dorthin, gerechnet ab Beginn der Aufzeichnung") }
            }
        }
    }
}
