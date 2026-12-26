import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

// Chooses a file from Documents or Downloads, the folders the app may see.
Page {
    id: page
    property string title
    property string patterns // "*.bsd *.bsdl"
    property var picked      // called with the URL
    allowedOrientations: Orientation.All

    SpaceBackground {}

    SilicaListView {
        id: list
        anchors.fill: parent
        model: phone.files(page.patterns)
        PullDownMenu { MenuItem { text: qsTr("Neu einlesen"); onClicked: list.model = phone.files(page.patterns) } }
        header: Column {
            width: list.width
            PageHeader { title: page.title; description: page.patterns }
            Note { text: qsTr("Gesucht wird in Dokumente und Downloads, samt Unterordnern.") }
            Item { width: 1; height: Theme.paddingLarge }
        }
        delegate: BackgroundItem {
            width: list.width
            height: Theme.itemSizeMedium
            onClicked: { page.picked(modelData.url); pageStack.pop() }
            Column {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                anchors.verticalCenter: parent.verticalCenter
                Label { width: parent.width; text: modelData.name; truncationMode: TruncationMode.Fade }
                Label {
                    width: parent.width; text: modelData.folder; truncationMode: TruncationMode.Fade
                    color: Theme.secondaryColor; font.pixelSize: Theme.fontSizeExtraSmall
                }
            }
        }
        ViewPlaceholder { enabled: list.count === 0; text: qsTr("Keine passenden Dateien gefunden") }
        VerticalScrollDecorator {}
    }
}
