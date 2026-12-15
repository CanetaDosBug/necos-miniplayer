import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "Schema.js" as Schema

// One row of the properties panel, built from the field's description in the Schema.
// Labels are English source strings, translated here (context "Schema" unless the field says otherwise).
ColumnLayout {
    id: row
    property var field
    property var value
    property var assets: ({})
    property var props: ({}) // all of the element's values (for fields that edit two keys)
    signal edited(var value)
    signal editedProp(string key, var value)
    signal pickFile(var field)
    spacing: 4

    readonly property string ctx: row.field.ctx || "Schema"
    readonly property string label: qsTranslate(ctx, row.field.l)

    Label {
        visible: row.field.t !== "bool"
        text: row.label
        color: Theme.dim
        font.pixelSize: 12
        Layout.fillWidth: true
        elide: Text.ElideRight
    }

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
        font.pixelSize: 11
        color: Theme.faint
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
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignRight
                text: Number(sl.value).toFixed((row.field.step || 0.01) >= 1 ? 0 : (row.field.step >= 0.1 ? 1 : 2))
                font.family: Theme.mono
                font.pixelSize: 11
                color: Theme.text
            }
        }
    }
    Component {
        id: colorC
        ColorField {
            value: row.value === undefined || row.value === null ? "" : String(row.value)
            optional: !!row.field.optional
            onEdited: (v) => row.edited(v)
        }
    }
    Component {
        id: boolC
        ToggleSwitch {
            text: row.label
            checked: !!row.value
            onToggled: row.edited(checked)
        }
    }
    Component {
        id: enumC
        ThemeComboBox {
            model: row.field.opts.map(o => ({ value: o[0], text: qsTranslate("Schema", o[1]) }))
            textRole: "text"
            valueRole: "value"
            currentIndex: row.field.opts.findIndex(o => o[0] === row.value)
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
                model: [{ value: "", text: qsTr("(app font: Adwaita Sans)") }]
                    .concat(Schema.bundledFonts.filter(f => f !== "Adwaita Sans").map(f => ({ value: f, text: "★ " + f })))
                    .concat(custom.map(n => ({ value: "asset:" + n, text: "📦 " + n })))
                    .concat(Qt.fontFamilies().filter(f => Schema.bundledFonts.indexOf(f) < 0).map(f => ({ value: f, text: f })))
                textRole: "text"
                valueRole: "value"
                currentIndex: Math.max(0, model.findIndex(o => o.value === (row.value || "")))
                onActivated: row.edited(currentValue)
            }
            PillButton { Layout.fillWidth: true; compact: true; text: qsTr("Import a font (.ttf/.otf)…"); onClicked: row.pickFile(row.field) }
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
                    size: 30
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
                        Label { text: modelData; color: Theme.faint; font.pixelSize: 11 }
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
                font.family: Theme.mono
                font.pixelSize: 12
                wrapMode: TextEdit.NoWrap
                selectByMouse: true
                placeholderText: row.field.k === "css" ? qsTr("/* paste the CSS here */") : qsTr("<!-- paste the HTML here -->")
                Keys.onEscapePressed: focus = false
                background: Rectangle { radius: 8; color: Theme.bg; border.color: parent.activeFocus ? Theme.accent2 : Theme.border }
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
                    font.family: Theme.mono
                    font.pixelSize: 11
                    wrapMode: TextEdit.WrapAnywhere
                    selectByMouse: true
                    background: Rectangle { radius: 8; color: Theme.bg; border.color: parent.activeFocus ? Theme.accent2 : Theme.border }
                    onTextChanged: if (activeFocus && text !== row.value) row.edited(text)
                }
            }
            PillButton { Layout.fillWidth: true; compact: true; iconName: "download"; text: qsTr("Import a shape from an .svg…"); onClicked: row.pickFile(row.field) }
        }
    }
    Component {
        id: imageC
        ColumnLayout {
            spacing: 4
            ThemeComboBox {
                Layout.fillWidth: true
                readonly property var custom: row.assetNames("image")
                model: (row.field.assetsOnly ? [{ value: "", text: qsTr("(none)") }] : Schema.builtinImages.map(o => ({ value: o[0], text: qsTranslate("Schema", o[1]) })))
                    .concat(custom.map(n => ({ value: "asset:" + n, text: "📷 " + n })))
                textRole: "text"
                valueRole: "value"
                currentIndex: Math.max(0, model.findIndex(o => o.value === row.value))
                onActivated: row.edited(currentValue)
            }
            PillButton { Layout.fillWidth: true; compact: true; iconName: "image"; text: qsTr("Choose an image/GIF from your computer…"); onClicked: row.pickFile(row.field) }
        }
    }
}
