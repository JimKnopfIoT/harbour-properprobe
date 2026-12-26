import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

Label {
    x: Theme.horizontalPageMargin
    width: parent.width - 2 * x
    wrapMode: Text.Wrap
    color: Theme.secondaryColor
    linkColor: Look.blue
    font.pixelSize: Theme.fontSizeExtraSmall
    onLinkActivated: Qt.openUrlExternally(link)
}
