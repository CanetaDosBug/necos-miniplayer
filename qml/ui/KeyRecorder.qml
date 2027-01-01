import QtQuick
import QtQuick.Controls

// Click, then press the key combination you want. Esc cancels, Backspace clears.
AbstractButton {
    id: rec
    property string sequence: ""
    signal recorded(string sequence)
    property bool listening: false
    property bool refused: false // for a moment, after keys that belong to someone else
    function refuse() { refused = true; calm.restart(); }
    onListeningChanged: if (listening) refused = false
    Timer { id: calm; interval: 3000; onTriggered: rec.refused = false }

    implicitWidth: Math.max(150, label.implicitWidth + 28)
    implicitHeight: Theme.hit
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: qsTr("Shortcut: %1").arg(rec.sequence || qsTr("none"))
    onClicked: { listening = true; forceActiveFocus(); }
    onActiveFocusChanged: if (!activeFocus) listening = false

    background: Item {
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 32
            radius: Theme.radius
            color: rec.listening ? Theme.accentSoft : Theme.field
            border.width: rec.listening || rec.visualFocus ? 2 : 1
            border.color: rec.listening || rec.visualFocus ? Theme.accent : rec.hovered ? Theme.ringStrong : Theme.ring
        }
    }
    contentItem: Label {
        id: label
        text: rec.listening ? qsTr("Press the keys…") : rec.refused ? qsTr("Another app uses it") : (rec.sequence || qsTr("(none)"))
        color: rec.listening ? Theme.accent : rec.refused ? Theme.danger : Theme.text
        font.family: Theme.font
        font.pixelSize: Theme.body
        font.weight: Font.DemiBold
        font.features: { "tnum": 1 }
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    function keyName(e) {
        const k = e.key;
        if (k >= Qt.Key_A && k <= Qt.Key_Z) return String.fromCharCode(k);
        if (k >= Qt.Key_0 && k <= Qt.Key_9) return String.fromCharCode(k);
        if (k >= Qt.Key_F1 && k <= Qt.Key_F24) return "F" + (k - Qt.Key_F1 + 1);
        const named = {
            [Qt.Key_Space]: "Space", [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up",
            [Qt.Key_Down]: "Down", [Qt.Key_Home]: "Home", [Qt.Key_End]: "End", [Qt.Key_Insert]: "Ins",
            [Qt.Key_PageUp]: "PgUp", [Qt.Key_PageDown]: "PgDown", [Qt.Key_Pause]: "Pause",
            [Qt.Key_Comma]: ",", [Qt.Key_Period]: ".", [Qt.Key_Slash]: "/", [Qt.Key_Semicolon]: ";",
            [Qt.Key_BracketLeft]: "[", [Qt.Key_BracketRight]: "]", [Qt.Key_Minus]: "-", [Qt.Key_Equal]: "="
        };
        return named[k] || "";
    }

    Keys.onPressed: (e) => {
        if (!listening)
            return;
        e.accepted = true;
        if (e.key === Qt.Key_Escape) {
            listening = false;
            return;
        }
        if (e.key === Qt.Key_Backspace || e.key === Qt.Key_Delete) {
            listening = false;
            recorded("");
            return;
        }
        const name = keyName(e);
        if (!name)
            return; // a modifier alone: keep waiting
        const mods = []; // in the order Qt writes them
        if (e.modifiers & Qt.MetaModifier) mods.push("Meta");
        if (e.modifiers & Qt.ControlModifier) mods.push("Ctrl");
        if (e.modifiers & Qt.AltModifier) mods.push("Alt");
        // A letter, alone or with Shift, would fire while you type elsewhere.
        if (!mods.length && !/^F\d+$/.test(name))
            return;
        if (e.modifiers & Qt.ShiftModifier) mods.push("Shift");
        listening = false;
        recorded(mods.concat([name]).join("+"));
    }
}
