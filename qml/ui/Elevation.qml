import QtQuick
import QtQuick.Effects

// Elevation 2 (menus, popups, dialogs, toasts): a soft shadow under a rounded rectangle. Put it
// inside the surface with `anchors.fill: parent; z: -1`. The GPU draws a real blur; the software
// renderer (pictures for the docs) gets a few stacked translucent layers that look the same.
Item {
    id: shadow
    property real radius: Theme.radiusDialog
    property real offsetY: 8
    property real blur: 24
    property color color: "#73000000" // black, 45 %
    readonly property bool gpu: shadow.GraphicsInfo.api !== GraphicsInfo.Software
                                && shadow.GraphicsInfo.api !== GraphicsInfo.Unknown

    Loader {
        anchors.fill: parent
        sourceComponent: shadow.gpu ? gpuShadow : layeredShadow
    }
    Component {
        id: gpuShadow
        RectangularShadow {
            offset.y: shadow.offsetY
            blur: shadow.blur
            radius: shadow.radius
            color: shadow.color
        }
    }
    Component {
        id: layeredShadow
        Item {
            Repeater {
                model: 6
                Rectangle {
                    required property int index
                    readonly property real grow: shadow.blur * (index + 1) / 6 * 0.6
                    x: -grow
                    y: -grow + shadow.offsetY
                    width: parent.width + 2 * grow
                    height: parent.height + 2 * grow
                    radius: shadow.radius + grow
                    color: Qt.rgba(0, 0, 0, shadow.color.a * 0.22 * (1 - index / 6))
                }
            }
        }
    }
}
