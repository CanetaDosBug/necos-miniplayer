import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Schema.js" as Schema

// One row of the properties panel, built from the field's description in the Schema: the label
// on the left, the control on the right (big text boxes span the row, under their label).
// Labels are English source strings, translated here (context "Schema" unless the field says otherwise).
GridLayout {
    id: row
    property var field
    property var value
    property var assets: ({})
    property var props: ({}) // all of the element's values (for fields that edit two keys)
    property var editor: null // (for colors: what the player has, and whose album is on the stage)
    property int labelWidth: 112
    signal edited(var value)
    signal editedProp(string key, var value)
    signal pickFile(var field)
    readonly property bool wide: field.t === "code" || field.t === "path"
    columns: wide ? 1 : 2
    columnSpacing: 8
    rowSpacing: 4

    readonly property string ctx: row.field.ctx || "Schema"
    readonly property string label: qsTranslate(ctx, row.field.l)
    // A switch shows what it does when nothing says otherwise ("auto" fields: on for clocks…).
    readonly property bool boolValue: row.value === undefined || row.value === null
                                      ? (row.field.auto ? !!row.field.auto(row.props) : false) : !!row.value

    Label {
        id: fieldLabel
        Layout.minimumWidth: row.wide ? 0 : row.labelWidth
        Layout.maximumWidth: row.wide ? Number.POSITIVE_INFINITY : row.labelWidth
        Layout.fillWidth: row.wide
        Layout.alignment: Qt.AlignTop
        Layout.topMargin: row.wide ? 0 : 8
        text: row.label
        color: Theme.dim
        wrapMode: Text.Wrap
        MouseArea { // the label of a switch flips it too
            anchors.fill: parent
            enabled: row.field.t === "bool"
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: row.edited(!row.boolValue)
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        Loader {
            Layout.fillWidth: true
            sourceComponent: {
                switch (row.field.t) {
                case "num": return numC;
                case "slider": return sliderC;
                case "color": return colorC;
                case "bool": return boolC;
                case "enum": return enumC;
                case "font": return fontC;
                case "image": return imageC;
                case "code": return codeC;
                case "path": return pathC;
                case "corners": return cornersC;
                case "hidden": return null;
                default: return textC;
                }
            }
        }
        Label {
            visible: !!row.field.hint
            text: row.field.hint ? qsTranslate(row.ctx, row.field.hint) : ""
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            font.pixelSize: Theme.small
            color: Theme.dim
        }
    }

    function assetNames(kind) {
        const out = [];
        for (const name in row.assets) {
            const isFont = !String(row.assets[name]).startsWith("data:image/");
            if ((kind === "font") === isFont)
                out.push(name);
        }
        return out;
    }

    Component {
        id: numC
        ThemeSpinBox {
            from: row.field.min !== undefined ? row.field.min : -9999
            to: row.field.max !== undefined ? row.field.max : 9999
            value: Math.round(row.value || 0)
            editable: true
            onValueModified: row.edited(value)
        }
    }
    Component {
        id: sliderC
        RowLayout {
            spacing: 8
            ThemeSlider {
                id: sl
                Layout.fillWidth: true
                from: row.field.min; to: row.field.max
                stepSize: row.field.step || 0.01
                value: row.value || 0
                onMoved: row.edited(Math.round(value * 1000) / 1000)
            }
            Label {
                Layout.preferredWidth: 34
                horizontalAlignment: Text.AlignRight
                text: Number(sl.value).toLocaleString(Qt.locale(), "f", (row.field.step || 0.01) >= 1 ? 0 : (row.field.step >= 0.1 ? 1 : 2))
                font.features: { "tnum": 1 }
                color: Theme.text
            }
        }
    }
    Component {
        id: colorC
        ColorField {
            value: row.value === undefined || row.value === null ? "" : String(row.value)
            optional: !!row.field.optional
            editor: row.editor
            onEdited: (v) => row.edited(v)
        }
    }
    Component {
        id: boolC
        RowLayout {
            ToggleSwitch {
                checked: row.boolValue
                Accessible.name: row.label
                onToggled: row.edited(checked)
            }
            Item { Layout.fillWidth: true }
        }
    }
    Component {
        id: enumC
        ThemeComboBox {
            // The Inspector's own lists are translated in its context, the Schema's in "Schema"
            // (also when the Inspector shows one of those).
            model: row.field.opts.map(o => {
                const own = qsTranslate(row.ctx, o[1]);
                return { value: o[0], text: own !== o[1] ? own : qsTranslate("Schema", o[1]) };
            })
            textRole: "text"
            valueRole: "value"
            // Players keep a weight as 600 or as "600"; one that isn't on the list is said as it is.
            currentIndex: row.field.opts.findIndex(o => String(o[0]) === String(row.value))
            displayText: currentIndex < 0 ? String(row.value ?? "") : currentText
            onActivated: row.edited(currentValue)
        }
    }
    Component {
        id: fontC
        ColumnLayout {
            spacing: 4
            ThemeComboBox {
                Layout.fillWidth: true
                readonly property var custom: row.assetNames("font")
                // App font, the bundled fonts, fonts stored in the player, then every system font.
                model: [{ value: "", text: qsTr("App font (Adwaita Sans)") }]
                    .concat(Schema.bundledFonts.filter(f => f !== "Adwaita Sans").map(f => ({ value: f, text: qsTr("%1 (built in)").arg(f) })))
                    .concat(custom.map(n => ({ value: "asset:" + n, text: qsTr("%1 (in this player)").arg(n) })))
                    .concat(Qt.fontFamilies().filter(f => Schema.bundledFonts.indexOf(f) < 0 && f !== "Neco Pixel") // (that one only has what others lack)
                              .map(f => ({ value: f, text: f })))
                textRole: "text"
                valueRole: "value"
                currentIndex: model.findIndex(o => o.value === (row.value || ""))
                // Another computer may have the font even when this one doesn't.
                displayText: currentIndex < 0 ? String(row.value || "") : currentText
                onActivated: row.edited(currentValue)
            }
            ThemeButton { Layout.fillWidth: true; compact: true; quiet: true; iconName: "download"; text: qsTr("Import a font…"); onClicked: row.pickFile(row.field) }
        }
    }
    // Corner radius: one value for all corners, or each corner on its own (toggle).
    Component {
        id: cornersC
        ColumnLayout {
            id: cornersBox
            spacing: 6
            readonly property var list: row.props && row.props.corners && row.props.corners.length === 4 ? row.props.corners : null
            RowLayout {
                spacing: 6
                ThemeSpinBox {
                    Layout.fillWidth: true
                    enabled: !cornersBox.list
                    from: row.field.min !== undefined ? row.field.min : 0
                    to: row.field.max !== undefined ? row.field.max : 400
                    value: Math.round(row.value || 0)
                    editable: true
                    onValueModified: row.edited(value)
                }
                IconButton {
                    iconName: "corners"
                    checkable: true
                    checked: !!cornersBox.list
                    tip: qsTr("Round each corner on its own")
                    onClicked: {
                        const r = Math.round(row.value || 0);
                        row.editedProp("corners", cornersBox.list ? null : [r, r, r, r]);
                    }
                }
            }
            GridLayout {
                visible: !!cornersBox.list
                columns: 2
                columnSpacing: 6
                rowSpacing: 4
                Layout.fillWidth: true
                Repeater {
                    model: [qsTr("Top left"), qsTr("Top right"), qsTr("Bottom left"), qsTr("Bottom right")]
                    delegate: ColumnLayout {
                        required property string modelData
                        required property int index
                        // grid order (TL, TR, BL, BR) → stored order (TL, TR, BR, BL)
                        readonly property int slot: [0, 1, 3, 2][index]
                        spacing: 1
                        Layout.fillWidth: true
                        Label { text: modelData; color: Theme.dim; font.pixelSize: Theme.small }
                        ThemeSpinBox {
                            Layout.fillWidth: true
                            from: 0
                            to: row.field.max !== undefined ? row.field.max : 400
                            editable: true
                            value: cornersBox.list ? Math.round(cornersBox.list[parent.slot]) : 0
                            onValueModified: {
                                const next = cornersBox.list.slice();
                                next[parent.slot] = value;
                                row.editedProp("corners", next);
                            }
                        }
                    }
                }
            }
        }
    }
    Component {
        id: textC
        ThemeTextField {
            text: row.value === undefined ? "" : row.value
            selectByMouse: true
            onTextEdited: row.edited(text)
            // Enter/Esc hand the keyboard back, so Del and arrows act on the element again.
            onAccepted: focus = false
            Keys.onEscapePressed: focus = false
        }
    }
    Component {
        id: codeC
        ScrollView {
            implicitHeight: 150
            TextArea {
                text: row.value === undefined ? "" : row.value
                font.family: Theme.mono // code
                font.pixelSize: Theme.small
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentInk
                placeholderTextColor: Theme.dim
                wrapMode: TextEdit.NoWrap
                selectByMouse: true
                placeholderText: row.field.k === "css" ? qsTr("/* paste the CSS here */") : qsTr("<!-- paste the HTML here -->")
                Keys.onEscapePressed: focus = false
                background: Rectangle { radius: Theme.radius; color: Theme.field; border.width: parent.activeFocus ? 2 : 1; border.color: parent.activeFocus ? Theme.accent : Theme.ring }
                onTextChanged: if (activeFocus && text !== row.value) row.edited(text)
            }
        }
    }
    Component {
        id: pathC
        ColumnLayout {
            spacing: 4
            ScrollView {
                Layout.fillWidth: true
                implicitHeight: 84
                TextArea {
                    text: row.value === undefined ? "" : row.value
                    font.family: Theme.mono // SVG path data
                    font.pixelSize: Theme.small
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentInk
                    wrapMode: TextEdit.WrapAnywhere
                    selectByMouse: true
                    KeyNavigation.priority: KeyNavigation.BeforeItem // Tab moves on: a path has none
                    Keys.onTabPressed: nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason)
                    Keys.onBacktabPressed: nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
                    background: Rectangle { radius: Theme.radius; color: Theme.field; border.width: parent.activeFocus ? 2 : 1; border.color: parent.activeFocus ? Theme.accent : Theme.ring }
                    onTextChanged: if (activeFocus && text !== row.value) row.edited(text)
                }
            }
            ThemeButton { Layout.fillWidth: true; compact: true; quiet: true; iconName: "download"; text: qsTr("Import a shape from an .svg…"); onClicked: row.pickFile(row.field) }
        }
    }
    Component {
        id: imageC
        ColumnLayout {
            spacing: 4
            ThemeComboBox {
                Layout.fillWidth: true
                readonly property var custom: row.assetNames("image")
                // (a shape that isn't offered any more is there for whoever has it)
                model: [{ value: "", text: qsTr("(none)") }]
                    .concat(row.field.assetsOnly ? [] : Schema.builtinImages.concat(Schema.retiredImages.filter(o => o[0] === row.value)).map(o => ({ value: o[0], text: qsTranslate("Schema", o[1]) })))
                    .concat(custom.map(n => ({ value: "asset:" + n, text: qsTr("%1 (in this player)").arg(n) })))
                textRole: "text"
                valueRole: "value"
                currentIndex: Math.max(0, model.findIndex(o => o.value === row.value))
                onActivated: row.edited(currentValue)
            }
            ThemeButton { Layout.fillWidth: true; compact: true; quiet: true; iconName: "image"; text: qsTr("Choose an image or GIF…"); onClicked: row.pickFile(row.field) }
        }
    }
}
