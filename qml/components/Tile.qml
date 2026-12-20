import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

BackgroundItem {
    id: tile
    property string glyph
    property string title
    property string subtitle
    property color accent: Look.orange

    height: Theme.itemSizeHuge * 1.15
    highlightedColor: "transparent"
    opacity: enabled ? 1 : 0.4

    Card {
        anchors { fill: parent; margins: Theme.paddingSmall }
        accent: tile.accent
        color: tile.highlighted ? Look.tint(tile.accent, 0.16) : Qt.rgba(1, 1, 1, 0.04)
        border.color: Look.tint(tile.accent, tile.highlighted ? 0.9 : 0.45)
    }
    Column {
        anchors.centerIn: parent
        width: parent.width - 2 * Theme.paddingLarge
        spacing: Theme.paddingSmall
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: tile.glyph; color: tile.accent
            font.pixelSize: Theme.fontSizeExtraLarge * 1.2
        }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: tile.title; color: Theme.primaryColor; font.bold: true
            truncationMode: TruncationMode.Fade
        }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: tile.subtitle; color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
    }
}
