import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

// A card around whatever is put into it, one below the other.
Card {
    default property alias content: inner.data
    x: Theme.horizontalPageMargin
    width: parent.width - 2 * x
    height: inner.height + 2 * Theme.paddingLarge
    Column {
        id: inner
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.paddingLarge }
        spacing: Theme.paddingMedium
    }
}
