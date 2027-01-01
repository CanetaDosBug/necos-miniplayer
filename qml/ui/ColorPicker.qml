import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Picking a color, next to what it is for: its shades, the hue, how see-through it is, the code, one
// from the screen, and the colors the player already has. The player shows it while you choose;
// Esc, Enter or a click elsewhere closes this.
Popup {
    id: pop
    property color from: "white" // the color there is
    property var others: []      // the player's own (stored codes)
    property real room: 0        // below the field, down to the edge of the window
    signal edited(string value)

    property real hue: 0
    property real saturation: 0
    property real brightness: 1
    property real alpha: 1
    property string code // stored: #AARRGGBB
    readonly property color pure: Qt.hsva(hue, 1, 1, 1)
    readonly property color solid: Qt.hsva(hue, saturation, brightness, 1)

    function take(c) {
        if (c.hsvHue >= 0 && c.hsvSaturation > 0) // (a gray has no hue: the one there was stays)
            hue = c.hsvHue;
        saturation = c.hsvSaturation;
        brightness = c.hsvValue;
        alpha = c.a;
    }
    function stored(c) { // (a color, or its code)
        const s = c.toString();
        return s.length === 7 ? "#ff" + s.slice(1) : s;
    }
    function choose(c) { code = stored(c); take(Qt.color(code)); edited(code); }
    function tell() { code = stored(Qt.hsva(hue, saturation, brightness, alpha)); edited(code); }

    y: room >= height + 12 ? (parent ? parent.height : 0) + 4 : -height - 4
    width: 256
    padding: 12
    margins: 8 // off the edges of the window
    modal: true
    dim: false // (the player is in sight all the time)
    focus: true
    transformOrigin: y < 0 ? Item.BottomLeft : Item.TopLeft
    background: Surface {}
    enter: DialogEnter {}
    exit: DialogExit {}
    onAboutToShow: {
        take(from);
        code = stored(from);
        if (alpha === 0) // no color so far: what you choose can be seen
            alpha = 1;
    }

    component Band: Slider {
        id: band
        property color ink
        property alias gradient: strip.gradient
        property bool seeThrough: false
        readonly property real end: handle.width / 2 / width // where the middle of the knob stops
        Layout.fillWidth: true
        implicitHeight: 24
        padding: 0
        hoverEnabled: true
        background: Item {
            Checker {
                anchors.fill: strip
                visible: band.seeThrough
                radius: strip.radius
            }
            Rectangle {
                id: strip
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 12
                radius: 6
            }
        }
        handle: Knob {
            x: band.visualPosition * (band.width - width)
            y: (band.height - height) / 2
            color: band.ink
            focused: band.activeFocus
        }
    }
    component Knob: Rectangle {
        property bool focused: false
        implicitWidth: 16
        implicitHeight: 16
        radius: width / 2
        border.width: focused ? 3 : 2
        border.color: "white"
        Rectangle { // (white on white)
            z: -1
            anchors.fill: parent
            anchors.margins: -1
            radius: width / 2
            color: "transparent"
            border.color: "#8c000000"
        }
    }

    contentItem: ColumnLayout {
        spacing: 8
        Keys.onReturnPressed: pop.close()
        Keys.onEnterPressed: pop.close()
        Item {
            id: shades
            Layout.fillWidth: true
            Layout.preferredHeight: 144
            focus: true
            activeFocusOnTab: true
            Accessible.role: Accessible.ColorChooser
            Accessible.name: qsTr("Saturation and brightness")
            Accessible.description: pop.code
            function put(s, b) {
                pop.saturation = Math.max(0, Math.min(1, s));
                pop.brightness = Math.max(0, Math.min(1, b));
                pop.tell();
            }
            Keys.onPressed: (e) => {
                const step = e.modifiers & Qt.ShiftModifier ? 0.1 : 0.01;
                const to = { [Qt.Key_Left]: [-step, 0], [Qt.Key_Right]: [step, 0], [Qt.Key_Up]: [0, step], [Qt.Key_Down]: [0, -step] }[e.key];
                e.accepted = !!to;
                if (to)
                    put(pop.saturation + to[0], pop.brightness + to[1]);
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "white" }
                    GradientStop { position: 1; color: pop.pure }
                }
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "#00000000" }
                    GradientStop { position: 1; color: "#ff000000" }
                }
            }
            MouseArea {
                anchors.fill: parent
                function put(m) { shades.put(m.x / width, 1 - m.y / height); }
                onPressed: (m) => { shades.forceActiveFocus(); put(m); }
                onPositionChanged: (m) => put(m)
            }
            Knob {
                x: pop.saturation * shades.width - width / 2
                y: (1 - pop.brightness) * shades.height - height / 2
                color: pop.solid
                focused: shades.activeFocus
            }
        }
        Band {
            id: hues
            Accessible.name: qsTr("Hue")
            value: pop.hue
            stepSize: 1 / 360
            ink: pop.pure
            onMoved: { pop.hue = value; pop.tell(); }
            gradient: Gradient {
                id: rainbow
                orientation: Gradient.Horizontal
                function at(i) { return hues.end + (1 - 2 * hues.end) * i / 6; }
                GradientStop { position: rainbow.at(0); color: "#ff0000" }
                GradientStop { position: rainbow.at(1); color: "#ffff00" }
                GradientStop { position: rainbow.at(2); color: "#00ff00" }
                GradientStop { position: rainbow.at(3); color: "#00ffff" }
                GradientStop { position: rainbow.at(4); color: "#0000ff" }
                GradientStop { position: rainbow.at(5); color: "#ff00ff" }
                GradientStop { position: rainbow.at(6); color: "#ff0000" }
            }
        }
        Band {
            id: veil
            Accessible.name: qsTr("Opacity")
            seeThrough: true
            value: pop.alpha
            stepSize: 0.01
            ink: pop.solid
            onMoved: { pop.alpha = value; pop.tell(); }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: veil.end; color: Qt.alpha(pop.solid, 0) }
                GradientStop { position: 1 - veil.end; color: pop.solid }
            }
        }
        RowLayout {
            spacing: 4
            ColorCode {
                id: typed
                Layout.fillWidth: true
                value: pop.code
                onEdited: (v) => { if (v.startsWith("#")) pop.choose(v); }
                onDone: pop.close()
            }
            IconButton {
                visible: screenColor.available
                hitSize: 32
                iconName: "dropper"
                tip: qsTr("Pick from the screen")
                onClicked: screenColor.pick()
                ScreenColor {
                    id: screenColor
                    onPicked: (c) => pop.choose(Qt.rgba(c.r, c.g, c.b, pop.alpha))
                }
            }
        }
        Label {
            Layout.topMargin: 4
            visible: pop.others.length > 0
            text: qsTr("In this player")
            font.pixelSize: Theme.small
            color: Theme.dim
        }
        Flow {
            Layout.fillWidth: true
            visible: pop.others.length > 0
            spacing: 4
            Repeater {
                model: pop.others
                delegate: AbstractButton {
                    id: chip
                    required property string modelData
                    implicitWidth: 22
                    implicitHeight: 22
                    hoverEnabled: true
                    focusPolicy: Qt.TabFocus
                    Accessible.name: typed.shown(modelData)
                    ToolTip.visible: hovered || visualFocus
                    ToolTip.delay: 600
                    ToolTip.text: typed.shown(modelData)
                    onClicked: pop.choose(modelData)
                    Keys.onReturnPressed: click()
                    Keys.onEnterPressed: click()
                    background: Swatch {
                        readonly property bool marked: chip.visualFocus || chip.modelData === pop.code
                        color: chip.modelData
                        line.width: marked ? 2 : 1
                        line.color: marked ? Theme.accent : chip.hovered ? Theme.dim : Theme.ringStrong
                    }
                }
            }
        }
    }
}
