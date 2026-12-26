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
    DisplayBlanking { preventBlanking: (session.running || session.pinSearch.busy || session.firmware.busy) && Qt.application.active }

    Timer {
        interval: 1500
        running: startPage.length > 0
        onTriggered: {
            pageStack.push(Qt.resolvedUrl("pages/" + startPage + (/Dialog$/.test(startPage) ? "" : "Page") + ".qml"), {}, PageStackAction.Immediate)
        }
    }
    Timer { // for pictures: upright, and further down on long pages
        id: scroll
        interval: 1000
        repeat: true
        running: startScroll >= 0
        onTriggered: {
            var page = pageStack.currentPage
            page.allowedOrientations = startLandscape ? Orientation.Landscape : Orientation.Portrait
            for (var i = 0; i < page.children.length; ++i) {
                var item = page.children[i]
                if (startScroll > 0 && item.contentHeight > item.height) item.contentY = Math.min(startScroll, item.contentHeight - item.height)
            }
        }
    }
}
