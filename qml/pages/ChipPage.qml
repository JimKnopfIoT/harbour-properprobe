import QtQuick 2.6
import Sailfish.Silica 1.0
import ProperProbe 1.0
import "../components"

Page {
    id: page
    property int device: firstKnown()
    function firstKnown() {
        for (var i = 0; i < session.devices.length; ++i)
            if (session.devices[i].name)
                return i
        return 0
    }
    readonly property var chip: session.devices.length > device ? session.devices[device] : ({ packages: [] })
    allowedOrientations: Orientation.All

    SpaceBackground {}

    SilicaFlickable { // only for the menu
        anchors.fill: parent
        contentHeight: height
        PullDownMenu {
            MenuItem { text: qsTr("Eigenschaften und Bauform"); onClicked: pageStack.push(Qt.resolvedUrl("DevicePage.qml"), { device: page.device }) }
            MenuItem {
                visible: session.roles.available
                enabled: !session.roles.busy
                text: session.roles.on ? qsTr("Pin-Funktionen nicht mehr lesen") : qsTr("Pin-Funktionen auslesen")
                onClicked: session.roles.on ? session.roles.stop() : pageStack.push(Qt.resolvedUrl("RolesDialog.qml"))
            }
            MenuItem { text: qsTr("Alle Chips"); onClicked: pageStack.push(Qt.resolvedUrl("ChipsPage.qml")) }
        }
    }

    // In landscape the chip gets the whole height and the rest stands beside it.
    PageHeader {
        id: head
        x: page.isLandscape ? panel.x : 0
        width: page.isLandscape ? panel.width : page.width
        title: chip.name || qsTr("Chip"); description: (chip.instruction === "EXTEST" ? qsTr("EXTEST · ProperProbe steuert die Pins")
                                                                 : chip.package || "") + (session.roles.on ? "  ·  " + qsTr("Pin-Funktionen · %1 Wechsel").arg(session.roles.changes) : "")
    }

    PackageItem {
        id: view
        x: Theme.paddingSmall
        y: page.isLandscape ? Theme.paddingSmall : head.height + Theme.paddingSmall
        width: (page.isLandscape ? panel.x : page.width) - 2 * x
        height: (page.isLandscape ? page.height : panel.y) - y - Theme.paddingSmall
        clip: true
        probe: session
        device: page.device
        fontSize: Theme.fontSizeTiny * 0.9
        Component.onCompleted: if (startPin.length > 0) select(startPin)

        PinchArea {
            anchors.fill: parent
            onPinchUpdated: {
                view.zoom(pinch.scale / pinch.previousScale, pinch.center.x, pinch.center.y)
                view.pan(pinch.center.x - pinch.previousCenter.x, pinch.center.y - pinch.previousCenter.y)
            }
            MouseArea {
                anchors.fill: parent
                preventStealing: true
                property real lastX
                property real lastY
                property bool moved
                onPressed: { lastX = mouse.x; lastY = mouse.y; moved = false }
                onPositionChanged: {
                    if (!moved && Math.abs(mouse.x - lastX) + Math.abs(mouse.y - lastY) < Theme.startDragDistance)
                        return
                    moved = true
                    view.pan(mouse.x - lastX, mouse.y - lastY)
                    lastX = mouse.x; lastY = mouse.y
                }
                onClicked: if (!moved) view.tap(mouse.x, mouse.y)
                onDoubleClicked: view.fit()
            }
        }
    }

    Label {
        anchors.centerIn: view
        width: view.width - 2 * Theme.horizontalPageMargin
        visible: !view.usable
        text: qsTr("Für dieses Gehäuse sind keine Pin-Nummern bekannt.")
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
        color: Theme.secondaryColor
    }

    Column {
        id: panel
        anchors { bottom: parent.bottom; bottomMargin: Theme.paddingLarge; right: parent.right }
        width: page.isLandscape ? page.width * 0.4 : page.width
        spacing: Theme.paddingSmall
        readonly property var pin: view.selected
        readonly property bool chosen: pin.number !== undefined
        readonly property bool seen: chosen && pin.entry >= 0

        Flow {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            spacing: Theme.paddingLarge
            Repeater {
                model: [[Look.green, qsTr("High")], [Look.orange, qsTr("High, vom Chip")], [Look.violet, qsTr("in den Kurven")]]
                Row {
                    spacing: Theme.paddingSmall
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.paddingMedium; height: width; radius: width / 2
                        color: index < 2 ? modelData[0] : "transparent"
                        border { width: 2; color: modelData[0] }
                    }
                    Label { text: modelData[1]; color: Theme.secondaryColor; font.pixelSize: Theme.fontSizeTiny }
                }
            }
        }
        Card {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            height: lines.height + 2 * Theme.paddingMedium
            accent: panel.chosen ? Look.blue : Look.grey
            Column {
                id: lines
                anchors { left: parent.left; right: show.left; margins: Theme.paddingLarge; verticalCenter: parent.verticalCenter }
                Label {
                    width: parent.width
                    text: panel.chosen ? panel.pin.number + "  ·  " + panel.pin.name : qsTr("Pin antippen")
                    font.bold: true
                    truncationMode: TruncationMode.Fade
                }
                Label {
                    width: parent.width
                    text: panel.seen ? qsTr("ein %1  ·  aus %2  ·  %3 Wechsel").arg(panel.pin.input).arg(panel.pin.output).arg(panel.pin.changes)
                        : panel.chosen ? qsTr("nicht beobachtbar") : qsTr("Mit zwei Fingern vergrößern")
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                    truncationMode: TruncationMode.Fade
                }
                Label {
                    visible: text.length > 0
                    width: parent.width
                    text: panel.seen && panel.pin.use ? panel.pin.use : session.roles.message
                    color: Look.violet
                    font.pixelSize: Theme.fontSizeExtraSmall
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                }
                RiskButton {
                    visible: panel.seen && panel.pin.drivable > 0
                    text: qsTr("Pin setzen")
                    onClicked: pageStack.push(Qt.resolvedUrl("DriveDialog.qml"), { pin: panel.pin.entry, label: panel.pin.name, canZ: panel.pin.drivable > 1 })
                }
            }
            Pill {
                id: show
                anchors { right: parent.right; rightMargin: Theme.paddingLarge; verticalCenter: parent.verticalCenter }
                visible: panel.seen
                text: "∿"
                accent: Look.violet
                active: panel.seen && panel.pin.wave
                onClicked: session.toggleWave(panel.pin.entry)
            }
        }
        // The waveform of the chosen pin, if it is switched on
        BackgroundItem {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            height: visible ? Theme.itemSizeLarge * 1.2 : 0
            visible: panel.seen && panel.pin.wave
            onClicked: pageStack.push(Qt.resolvedUrl("WavesPage.qml"))
            WaveItem {
                anchors.fill: parent
                probe: session
                pin: panel.seen ? panel.pin.entry : -1
                fontSize: Theme.fontSizeTiny
                rowHeight: Theme.itemSizeLarge * 1.2 - 2 * Theme.fontSizeTiny
            }
        }
        Label {
            x: Theme.horizontalPageMargin
            visible: panel.seen && panel.pin.wave
            text: qsTr("Antippen zeigt alle gewählten Kurven")
            color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeTiny
        }
    }
}
