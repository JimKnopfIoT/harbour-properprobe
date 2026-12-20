import QtQuick 2.6
import Sailfish.Silica 1.0
import ProperProbe 1.0
import "../components"

Page {
    id: page
    allowedOrientations: Orientation.All

    SpaceBackground {}

    PageHeader {
        id: head
        title: qsTr("Kurven")
        description: wave.cursorA >= 0 && wave.cursorB >= 0
                     ? "B − A = " + duration(wave.cursorB - wave.cursorA)
                     : wave.cursorA >= 0 ? "A = " + wave.cursorA.toFixed(4) + " s"
                     : Probe.waveCount > 0 ? qsTr("Name antippen: Daten der Leitung") : Probe.status
        function duration(s) {
            var a = Math.abs(s)
            return a < 0.001 ? (s * 1e6).toFixed(0) + " µs" : a < 1 ? (s * 1000).toFixed(3) + " ms" : s.toFixed(4) + " s"
        }
    }

    WaveItem {
        id: wave
        anchors { top: head.bottom; bottom: tools.top; left: parent.left; right: parent.right; margins: Theme.paddingMedium }
        probe: Probe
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
                property bool vertical
                onClicked: {
                    if (moved) return
                    var pin = wave.nameAt(mouse.x, mouse.y)
                    if (pin >= 0) pageStack.push(Qt.resolvedUrl("LinePage.qml"), { pin: pin })
                    else wave.placeCursor(mouse.x, mouse.y, false)
                }
                onPressAndHold: if (!moved) wave.placeCursor(mouse.x, mouse.y, true)
            }
        }
    }

    Label {
        anchors.centerIn: wave
        visible: Probe.waveCount === 0
        text: qsTr("Keine Kurven gewählt")
        color: Theme.secondaryColor
    }

    Flow {
        id: tools
        anchors { bottom: parent.bottom; bottomMargin: Theme.paddingMedium }
        x: Theme.horizontalPageMargin
        width: parent.width - 2 * x
        spacing: Theme.paddingMedium
        Pill {
            text: Probe.running ? "❚❚" : "▶"
            accent: Probe.running ? Look.orange : Look.green
            onClicked: Probe.running ? Probe.stop() : Probe.start()
        }
        Pill { text: "−"; onClicked: wave.zoom(2, wave.width / 2) }
        Pill { text: "+"; onClicked: wave.zoom(0.5, wave.width / 2) }
        Pill { text: qsTr("Alles"); onClicked: wave.fit() }
        Pill { text: qsTr("Live"); active: wave.follow; onClicked: wave.follow = !wave.follow }
        Pill {
            visible: wave.cursorA >= 0 || wave.cursorB >= 0
            text: "A B ×"; accent: Look.blue
            onClicked: wave.clearCursors()
        }
    }
}
