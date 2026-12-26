import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// One pin, sampled as fast as possible, and what its pattern means.
Page {
    id: page
    property int pin: startPin.length > 0 ? session.findPin(startPin) : -1
    property var report: ({ kind: "unknown", rate: 0, edges: 0, wave: [], samples: 0, text: "", hex: "", baud: 0 })
    readonly property bool measured: report.rate > 0
    allowedOrientations: Orientation.All

    function duration(s) {
        return s < 0.001 ? (s * 1e6).toFixed(0) + " µs" : s < 1 ? (s * 1000).toFixed(2) + " ms" : s.toFixed(2) + " s"
    }
    function hertz(f) { return f < 1000 ? f.toFixed(1) + " Hz" : (f / 1000).toFixed(2) + " kHz" }

    readonly property string headline: !measured ? (session.demo ? qsTr("Nur mit echtem Adapter") : session.running ? qsTr("Messung beginnt") : qsTr("Angehalten"))
        : report.kind === "quiet" ? (report.level ? qsTr("Ruhig, High") : qsTr("Ruhig, Low"))
        : report.kind === "fast" ? qsTr("Zu schnell")
        : report.kind === "clock" ? qsTr("Takt %1").arg(hertz(report.frequency))
        : report.kind === "uart" ? qsTr("Vermutlich UART, %1 Baud").arg(report.baud)
        : qsTr("Kein bekanntes Muster")
    readonly property string explanation: !measured ? (session.demo ? qsTr("Das Demo-Board kann eine Leitung nicht schnell abtasten.") : "")
        : report.kind === "quiet" ? qsTr("In der Messzeit kam kein Wechsel.")
        : report.kind === "fast" ? qsTr("Die Pulse sind kürzer als der Abstand der Abtastungen. Die Daten lassen sich so nicht lesen.")
        : report.kind === "clock" ? qsTr("Gleichmäßige Pulse, %1 % der Zeit High (Takt oder PWM)").arg(Math.round(report.duty * 100))
        : report.kind === "uart" ? (report.hex.length > 0 ? qsTr("8 Datenbits, keine Parität. Zwischen den Messfenstern fehlen Daten.")
                                                        : qsTr("Die Bitlänge passt, aber ohne Pausen ist nicht erkennbar, wo ein Byte beginnt."))
        : qsTr("Es gibt Wechsel, aber sie passen weder zu einem Takt noch zu UART.")

    onStatusChanged: {
        if (status === PageStatus.Active) { session.start(); session.watchLine(pin) }
        else if (status === PageStatus.Deactivating) session.watchLine(-1)
    }
    Component.onDestruction: session.watchLine(-1)

    Timer {
        interval: 500; repeat: true
        running: page.status === PageStatus.Active && Qt.application.active
        onTriggered: { page.report = session.lineReport(); plot.requestPaint() }
    }

    SpaceBackground {}

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge

        Column {
            id: content
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader {
                title: session.pinLabel(page.pin)
                description: session.pinFunction(page.pin) ? qsTr("möglich: %1").arg(session.pinFunction(page.pin)) : ""
            }
            Card {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                height: texts.height + 2 * Theme.paddingLarge
                Column {
                    id: texts
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.paddingLarge }
                    spacing: Theme.paddingSmall
                    Label {
                        width: parent.width; wrapMode: Text.Wrap
                        text: page.headline
                        color: page.report.kind === "fast" ? Look.orange : page.report.kind === "uart" || page.report.kind === "clock" ? Look.green : Theme.primaryColor
                        font.pixelSize: Theme.fontSizeLarge
                    }
                    Label {
                        width: parent.width; wrapMode: Text.Wrap
                        visible: text.length > 0
                        text: page.explanation
                        color: Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeSmall
                    }
                    Label {
                        width: parent.width; wrapMode: Text.Wrap
                        visible: page.measured
                        text: qsTr("%1 Abtastungen/s  ·  %2 Wechsel in %3").arg(Math.round(page.report.rate)).arg(page.report.edges).arg(page.duration(page.report.seconds || 0))
                              + (page.report.median > 0 ? "\n" + qsTr("Pulse: kürzester %1, typisch %2").arg(page.duration(page.report.shortest)).arg(page.duration(page.report.median)) : "")
                        color: Theme.secondaryHighlightColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }
                }
            }
            SectionHeader { text: qsTr("Letztes Messfenster"); visible: page.measured }
            Canvas {
                id: plot
                visible: page.measured
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                height: Theme.itemSizeMedium
                onPaint: {
                    var c = getContext("2d"), r = page.report
                    c.clearRect(0, 0, width, height)
                    if (!r.samples) return
                    c.strokeStyle = Look.green; c.lineWidth = 3
                    c.beginPath()
                    var at = 0, high = false
                    for (var i = 0; i < r.wave.length; ++i) {
                        if (i === 0 && r.wave[0] === 0) { high = true; continue } // starts high
                        var y = high ? 4 : height - 4
                        if (at === 0) c.moveTo(0, y); else c.lineTo(at / r.samples * width, y)
                        at += r.wave[i]
                        c.lineTo(at / r.samples * width, y)
                        high = !high
                    }
                    c.stroke()
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                visible: page.measured
                text: qsTr("Breite: %1").arg(page.duration(page.report.samples / page.report.rate))
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeTiny
            }
            SectionHeader { text: qsTr("Text"); visible: page.report.hex.length > 0 }
            Label {
                x: Theme.horizontalPageMargin; width: parent.width - 2 * x
                visible: page.report.hex.length > 0
                text: page.report.text; textFormat: Text.PlainText
                font { family: "monospace"; pixelSize: Theme.fontSizeSmall }
                wrapMode: Text.WrapAnywhere
            }
            SectionHeader { text: qsTr("Hex"); visible: page.report.hex.length > 0 }
            Label {
                x: Theme.horizontalPageMargin; width: parent.width - 2 * x
                visible: page.report.hex.length > 0
                text: page.report.hex
                color: Theme.secondaryColor
                font { family: "monospace"; pixelSize: Theme.fontSizeExtraSmall }
                wrapMode: Text.Wrap
            }
        }
        VerticalScrollDecorator {}
    }
}
