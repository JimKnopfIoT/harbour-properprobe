import QtQuick 2.6
import Sailfish.Silica 1.0
import Nemo.KeepAlive 1.2
import "pages"
import "cover"

ApplicationWindow {
    initialPage: Component { MainPage { } }
    cover: Component { CoverPage { } }
    allowedOrientations: defaultAllowedOrientations

    // Watching pins takes both hands at the board.
    DisplayBlanking { preventBlanking: Probe.running && Qt.application.active }

    Timer {
        interval: 1500
        running: startPage.length > 0
        onTriggered: pageStack.push(Qt.resolvedUrl("pages/" + startPage + "Page.qml"), {}, PageStackAction.Immediate)
    }
}
