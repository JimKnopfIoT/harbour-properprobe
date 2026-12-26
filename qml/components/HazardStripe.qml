import QtQuick 2.6
import Sailfish.Silica 1.0
import "."

// Marks everything that changes the connected device.
Item {
    id: stripe
    width: parent.width
    height: Theme.paddingMedium
    clip: true
    Repeater {
        model: Math.ceil(stripe.width / (2.4 * Theme.paddingMedium)) + 1
        Rectangle {
            x: index * 2.4 * Theme.paddingMedium - Theme.paddingMedium; y: -Theme.paddingMedium
            width: Theme.paddingMedium * 1.1; height: 3 * Theme.paddingMedium
            rotation: 35
            color: Look.red
            antialiasing: true
        }
    }
}
