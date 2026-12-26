import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page
    property int device: 0
    allowedOrientations: Orientation.All

    SpaceBackground {}

    SilicaListView {
        id: list
        anchors.fill: parent
        model: phone.files("*.bsd *.bsdl *.bsm")

        PullDownMenu {
            MenuItem { text: qsTr("Neu einlesen"); onClicked: list.model = phone.files("*.bsd *.bsdl *.bsm") }
        }

        header: Column {
            width: list.width
            PageHeader { title: qsTr("BSDL-Datei"); description: qsTr("Chip %1").arg(page.device) }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                textFormat: Text.StyledText
                linkColor: Look.blue
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeExtraSmall
                text: qsTr("Gesucht wird in Dokumente und Downloads, samt Unterordnern. BSDL-Dateien gibt es beim Chiphersteller oder auf %1. Der Name muss genau zur Chipfamilie passen.").arg("<a href=\"https://bsdl.info\">bsdl.info</a>")
                onLinkActivated: Qt.openUrlExternally(link)
            }
            Item { width: 1; height: Theme.paddingLarge }
        }
        delegate: BackgroundItem {
            width: list.width
            height: Theme.itemSizeMedium
            onClicked: {
                session.assignBsdl(page.device, modelData.url)
                pageStack.pop()
            }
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
        ViewPlaceholder { enabled: list.count === 0; text: qsTr("Keine BSDL-Dateien gefunden") }
        VerticalScrollDecorator {}
    }
}
