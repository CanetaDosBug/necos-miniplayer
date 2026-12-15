import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// Songs liked with the ♥ button, from any app. Music apps don't let other programs like songs
// for them, so the list lives here; each song can be opened on Spotify, YouTube Music or YouTube.
Item {
    id: page
    property var toast
    signal addLikeButtonRequested()
    property string search: ""
    readonly property var songs: {
        const q = search.trim().toLowerCase();
        return Media.likedSongs.filter(s => !q || (s.title + " " + s.artist + " " + s.album + " " + s.app).toLowerCase().indexOf(q) >= 0);
    }

    function openOn(site, song) {
        const q = encodeURIComponent((song.title + " " + song.artist).trim());
        const urls = {
            spotify: "https://open.spotify.com/search/" + q,
            ytmusic: "https://music.youtube.com/search?q=" + q,
            youtube: "https://www.youtube.com/results?search_query=" + q
        };
        Qt.openUrlExternally(urls[site]);
    }

    FileDialog {
        id: exportDialog
        title: qsTr("Export liked songs")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "csv"
        nameFilters: [qsTr("Spreadsheet (*.csv)")]
        onAccepted: {
            const err = Media.exportLiked(selectedFile);
            page.toast.show(err ? err : qsTr("Exported!"), !!err);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 28
        anchors.rightMargin: 28
        anchors.topMargin: 20
        anchors.bottomMargin: 16
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            ColumnLayout {
                spacing: 4
                Label { text: qsTr("Liked songs"); color: Theme.text; font.pixelSize: 28; font.weight: Font.Bold }
                Label {
                    text: qsTr("Songs you liked with the ♥ button on the player, from any app.")
                    color: Theme.dim
                    font.pixelSize: 13
                }
            }
            Item { Layout.fillWidth: true }
            TextField {
                id: searchField
                Layout.preferredWidth: 240
                Layout.preferredHeight: 34
                leftPadding: 34
                placeholderText: qsTr("Search liked songs…")
                placeholderTextColor: Theme.faint
                color: Theme.text
                text: page.search
                onTextEdited: page.search = text
                Keys.onEscapePressed: { text = ""; page.search = ""; focus = false; }
                background: Rectangle {
                    radius: 17
                    color: Theme.panel
                    border.color: searchField.activeFocus ? Theme.accent2 : Theme.border
                    Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; name: "search"; color: Theme.dim }
                }
            }
            PillButton {
                text: qsTr("Export .csv")
                iconName: "upload"
                enabled: Media.likedSongs.length > 0
                onClicked: {
                    exportDialog.selectedFile = "liked-songs.csv";
                    exportDialog.open();
                }
            }
        }

        // What can and can't be liked, said plainly.
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: hintRow.implicitHeight + 20
            radius: Theme.radiusSmall
            color: Theme.panel
            border.color: Theme.border
            RowLayout {
                id: hintRow
                anchors.fill: parent
                anchors.margins: 10
                spacing: 10
                Icon { Layout.preferredWidth: 18; Layout.preferredHeight: 18; name: "heart"; color: Theme.accent }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: Theme.dim
                    font.pixelSize: 12
                    text: qsTr("Spotify, YouTube Music and the others don't let other apps like songs in your account, so your likes are kept here, from every app together. Add a ♥ button to your player in the editor (Button → Action: Like).")
                }
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: page.visible ? page.songs : [] // nothing to build while another tab is shown
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            delegate: Rectangle {
                id: row
                required property var modelData
                width: list.width
                height: 64
                radius: Theme.radiusSmall
                color: rowHover.hovered ? Theme.panel2 : Theme.panel
                border.color: Theme.border
                HoverHandler { id: rowHover }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 12

                    Rectangle { // album art
                        Layout.preferredWidth: 46
                        Layout.preferredHeight: 46
                        radius: 9
                        clip: true
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#ff9ad5" }
                            GradientStop { position: 1; color: "#8b5cf6" }
                        }
                        Icon {
                            anchors.centerIn: parent
                            width: 20; height: 20
                            name: "note"
                            color: "#ccffffff"
                            visible: art.status !== Image.Ready
                        }
                        Image {
                            id: art
                            anchors.fill: parent
                            source: row.modelData.art || ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize: Qt.size(96, 96)
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Label {
                            Layout.fillWidth: true
                            text: row.modelData.title
                            color: Theme.text
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Label {
                            Layout.fillWidth: true
                            text: [row.modelData.artist, row.modelData.album].filter(x => !!x).join(" · ")
                            color: Theme.dim
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }
                    Label {
                        text: (row.modelData.app || "") + (row.modelData.date ? "  ·  " + new Date(row.modelData.date).toLocaleDateString(Qt.locale(), Locale.ShortFormat) : "")
                        color: Theme.faint
                        font.pixelSize: 11
                    }
                    IconButton { iconName: "open"; tip: qsTr("Find it on Spotify"); onClicked: page.openOn("spotify", row.modelData) }
                    IconButton { iconName: "notes"; tip: qsTr("Find it on YouTube Music"); onClicked: page.openOn("ytmusic", row.modelData) }
                    IconButton { iconName: "play"; tip: qsTr("Find it on YouTube"); onClicked: page.openOn("youtube", row.modelData) }
                    IconButton {
                        iconName: "heart"
                        tint: Theme.accent
                        tip: qsTr("Remove from liked songs")
                        onClicked: Media.removeLiked(row.modelData.index)
                    }
                }
            }

            Label { // nothing matches the search
                anchors.centerIn: parent
                visible: list.count === 0 && page.search !== ""
                color: Theme.faint
                font.pixelSize: 13
                text: qsTr("No liked song matches your search.")
            }
            // Nothing liked yet: what to do about it, with the button that does it.
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(list.width - 40, 440)
                visible: list.count === 0 && page.search === ""
                spacing: 14
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 120
                    Layout.preferredHeight: 96
                    Rectangle {
                        anchors.centerIn: parent
                        width: 96
                        height: 96
                        radius: 48
                        gradient: Gradient {
                            GradientStop { position: 0; color: "#33ff8fc7" }
                            GradientStop { position: 1; color: "#26b07cff" }
                        }
                        border.color: Theme.borderStrong
                    }
                    Icon { anchors.centerIn: parent; width: 48; height: 48; name: "heartOutline"; color: Theme.accent }
                    Icon { x: 6; y: 8; width: 22; height: 22; name: "note"; color: Theme.accent2; rotation: -14 }
                    Icon { x: 92; y: 60; width: 18; height: 18; name: "sparkle"; color: "#ffd166" }
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: Theme.text
                    font.pixelSize: 15
                    text: qsTr("Tap ♥ on your player while a song plays, and it lands here.")
                }
                PillButton {
                    Layout.alignment: Qt.AlignHCenter
                    primary: true
                    iconName: "heart"
                    text: qsTr("Add a ♥ button to my player")
                    onClicked: page.addLikeButtonRequested()
                }
            }
        }
    }
}
