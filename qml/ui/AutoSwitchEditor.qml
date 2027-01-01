import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Settings → Floating player → "Switch player automatically": a player for each music app, and
// one for the night.
ColumnLayout {
    id: editor
    spacing: 8

    property var players: []
    function refresh() {
        players = Skins.listSkins().map(s => ({ id: s.id, name: s.displayName }));
    }
    Component.onCompleted: refresh()
    Connections {
        target: Skins
        function onSkinsChanged() { editor.refresh(); }
    }
    // "No rule" first, then every player.
    readonly property var choices: [{ id: "", name: qsTr("Don't switch") }].concat(players)
    function skinFor(app) {
        const r = AutoSwitch.rules.find(x => x.app === app);
        return r ? r.skin : "";
    }

    component PlayerPicker: ThemeComboBox {
        property string skin
        signal picked(string id)
        model: editor.choices
        textRole: "name"
        valueRole: "id"
        currentIndex: Math.max(0, editor.choices.findIndex(c => c.id === skin))
        onActivated: picked(currentValue)
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.minimumHeight: Theme.hit
        spacing: 8
        Label {
            Layout.fillWidth: true
            text: qsTr("Switch player automatically")
            color: Theme.text
            wrapMode: Text.Wrap
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: AutoSwitch.enabled = !AutoSwitch.enabled }
        }
        HelpTip { tip: qsTr("Rules act when the music app changes or the night begins and ends. A player you pick by hand stays until then; when no rule applies any more, your own pick comes back.") }
        ToggleSwitch {
            Accessible.name: qsTr("Switch player automatically")
            checked: AutoSwitch.enabled
            onToggled: AutoSwitch.enabled = checked
        }
    }

    ColumnLayout {
        visible: AutoSwitch.enabled
        Layout.fillWidth: true
        Layout.leftMargin: 12
        spacing: 4

        Label { text: qsTr("When the music comes from…"); color: Theme.dim; Layout.topMargin: 4 }
        Repeater {
            model: Media.sources
            delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumHeight: Theme.hit
                spacing: 10
                Label {
                    text: modelData.name
                    textFormat: Text.PlainText
                    color: Theme.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Icon { Layout.preferredWidth: 16; Layout.preferredHeight: 16; name: "chevron"; rotation: -90; color: Theme.dim }
                PlayerPicker {
                    Layout.preferredWidth: 240
                    Accessible.name: modelData.name
                    skin: editor.skinFor(modelData.key)
                    onPicked: (id) => AutoSwitch.setRule(modelData.key, id)
                }
            }
        }
        Label {
            visible: Media.sources.length === 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.dim
            text: qsTr("Music apps show up here as soon as they play something.")
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; Layout.topMargin: 6; Layout.bottomMargin: 6; color: Theme.ring }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ToggleSwitch {
                id: nightOn
                text: qsTr("At night, from")
                checked: !!AutoSwitch.night.on
                onToggled: editor.saveNight()
            }

            ThemeTextField {
                id: fromField
                Layout.preferredWidth: 64
                enabled: nightOn.checked
                horizontalAlignment: Text.AlignHCenter
                tabular: true
                text: AutoSwitch.night.from || "22:00"
                onActiveFocusChanged: if (!activeFocus) text = Qt.binding(() => AutoSwitch.night.from || "22:00") // (half an hour isn't one)
                validator: RegularExpressionValidator { regularExpression: /^([01]?\d|2[0-3]):[0-5]\d$/ }
                Accessible.name: qsTr("Night starts at")
                onEditingFinished: editor.saveNight()
            }
            Label { text: qsTr("to"); color: nightOn.checked ? Theme.text : Theme.disabled }
            ThemeTextField {
                id: toField
                Layout.preferredWidth: 64
                enabled: nightOn.checked
                horizontalAlignment: Text.AlignHCenter
                tabular: true
                text: AutoSwitch.night.to || "07:00"
                onActiveFocusChanged: if (!activeFocus) text = Qt.binding(() => AutoSwitch.night.to || "07:00")
                validator: RegularExpressionValidator { regularExpression: /^([01]?\d|2[0-3]):[0-5]\d$/ }
                Accessible.name: qsTr("Night ends at")
                onEditingFinished: editor.saveNight()
            }
            Item { Layout.fillWidth: true }
        }
        PlayerPicker {
            id: nightSkin
            Layout.fillWidth: true
            Accessible.name: qsTr("Player for the night")
            enabled: nightOn.checked
            skin: AutoSwitch.night.skin || ""
            onPicked: editor.saveNight()
        }
    }
    function saveNight() {
        AutoSwitch.setNight(nightOn.checked, fromField.text, toField.text, nightSkin.currentValue || "");
    }
}
