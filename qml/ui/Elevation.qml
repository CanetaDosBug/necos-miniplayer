import QtQuick

// Elevation 2 (menus, popups, dialogs, toasts): a soft shadow under a rounded rectangle. Put it
// inside the surface with `anchors.fill: parent; z: -1`. The GPU draws a real blur; the software
// renderer (pictures for the docs) gets a few stacked translucent layers that look the same.
Item {
    id: shadow
    property real radius: Theme.radiusDialog
    property real offsetY: 8
    property real blur: 24
    property color color: "#73000000" // black, 45 %
    readonly property bool gpuApi: shadow.GraphicsInfo.api !== GraphicsInfo.Software
                                   && shadow.GraphicsInfo.api !== GraphicsInfo.Unknown
    // The blurred shadow (RectangularShadow) came with Qt 6.9: it is made from text, so on Qt 6.8
    // the app still loads (and gets the stacked layers instead).
    property Item gpuShadow: null
    readonly property bool gpu: gpuApi && gpuShadow !== null

    function makeGpuShadow() {
        if (!gpuApi || gpuShadow)
            return;
        try {
            gpuShadow = Qt.createQmlObject("import QtQuick\nimport QtQuick.Effects\n"
                + "RectangularShadow { anchors.fill: parent; visible: parent.gpuApi; offset.y: parent.offsetY; blur: parent.blur; "
                + "radius: parent.radius; color: parent.color }", shadow, "ElevationGpuShadow");
        } catch (e) {
            gpuShadow = null;
        }
    }
    Component.onCompleted: makeGpuShadow()
    onGpuApiChanged: makeGpuShadow() // (the window it is in can change, or know its API late)

    Loader {
        anchors.fill: parent
        active: !shadow.gpu
        sourceComponent: Item {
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
