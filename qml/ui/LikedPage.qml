import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import "Shelf.js" as Shelf

// Songs liked with the like button, from any app. Music apps don't let other programs like songs
// for them, so the list lives here; each song can be opened on Spotify, YouTube Music or YouTube.
Item {
    id: page
    property var toast
    signal addLikeButtonRequested()
    property string search: ""
    readonly property var songs: {
        const q = Shelf.plain(search.trim());
        return Media.likedSongs.filter(s => !q || Shelf.plain([s.title, s.artist, s.album, s.app].join(" ")).indexOf(q) >= 0);
    }
    readonly property bool none: Media.likedSongs.length === 0
    function find() { if (!none) { searchField.forceActiveFocus(Qt.ShortcutFocusReason); searchField.selectAll(); } }
    onNoneChanged: if (none) search = ""
    // The player in use already has a like button: there is none to offer.
    readonly property bool canLike: {
        const text = visible && none ? Skins.loadSkin(Skins.activeSkinId) : "";
        return !text || JSON.parse(text).elements.some(e => e.click === "like" || e.type === "button" && e.props && e.props.action === "like");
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

    ThemeMenu { // (one for the whole list)
        id: findMenu
        property var song
        transformOrigin: Item.TopRight
        ThemeMenuItem { text: "Spotify"; onTriggered: page.openOn("spotify", findMenu.song) }
        ThemeMenuItem { text: "YouTube Music"; onTriggered: page.openOn("ytmusic", findMenu.song) }
        ThemeMenuItem { text: "YouTube"; onTriggered: page.openOn("youtube", findMenu.song) }
    }
    FileDialog {
        id: exportDialog
        title: qsTr("Export liked songs")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "csv"
        nameFilters: [qsTr("Spreadsheet (*.csv)")]
        onAccepted: {
            const err = Media.exportLiked(selectedFile);
            page.toast.show(err ? err : qsTr("Exported"), !!err);
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 24
        anchors.rightMargin: 24
        anchors.topMargin: 16
        anchors.bottomMargin: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Layout.minimumHeight: Theme.hit
            spacing: 8
            Label {
                text: qsTr("Liked songs")
                color: Theme.text
                font.pixelSize: Theme.heading
                font.weight: Font.DemiBold
            }
            Label {
                visible: !page.none
                text: Media.likedSongs.length
                color: Theme.dim
                font.features: { "tnum": 1 }
            }
            Item { Layout.fillWidth: true }
            ThemeTextField {
                id: searchField
                visible: !page.none
                Layout.preferredWidth: 240
                leftPadding: 34
                placeholderText: qsTr("Search liked songs…")
                Accessible.name: qsTr("Search liked songs")
                text: page.search
                onTextEdited: page.search = text
                Keys.onEscapePressed: (e) => { e.accepted = text !== ""; text = ""; page.search = ""; }
                Icon { x: 11; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; name: "search"; color: Theme.dim }
            }
            ThemeButton {
                text: qsTr("Export .csv…")
                visible: !page.none
                onClicked: {
                    exportDialog.selectedFile = "liked-songs.csv";
                    exportDialog.open();
                }
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 0
            model: page.visible ? page.songs : [] // nothing to build while another tab is shown
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            // One song a row, its columns lined up: art, title and artist, album, app, date, actions.
            delegate: Rectangle {
                id: row
                required property var modelData
                width: list.width
                height: 60
                radius: Theme.radius
                color: rowHover.hovered ? Theme.hover : "transparent"
                HoverHandler { id: rowHover }
                Rectangle { anchors.bottom: parent.bottom; x: 8; width: parent.width - 16; height: 1; color: Theme.ring; visible: !rowHover.hovered }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 4
                    spacing: 12

                    Rectangle { // album art
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        radius: Theme.radius
                        color: "#14ffffff"
                        clip: true
                        Icon {
                            anchors.centerIn: parent
                            width: 20; height: 20
                            name: "note"
                            color: Theme.dim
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
                        Layout.preferredWidth: 3
                        spacing: 1
                        Label {
                            Layout.fillWidth: true
                            text: row.modelData.title
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignLeft // right-to-left titles stay in the column
                            color: Theme.text
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: row.modelData.artist || ""
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignLeft
                            color: Theme.dim
                            elide: Text.ElideRight
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 2
                        text: row.modelData.album || ""
                        textFormat: Text.PlainText
                        horizontalAlignment: Text.AlignLeft
                        color: Theme.dim
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.preferredWidth: Math.max(148, Math.min(190, list.width * 0.14)) // at least "YouTube Music (Brave)"
                        text: row.modelData.app || ""
                        textFormat: Text.PlainText
                        color: Theme.dim
                        elide: Text.ElideRight
                    }
                    Label {
                        Layout.preferredWidth: 84
                        horizontalAlignment: Text.AlignRight
                        text: row.modelData.date ? new Date(row.modelData.date).toLocaleDateString(Qt.locale(), Locale.ShortFormat) : ""
                        color: Theme.dim
                        font.features: { "tnum": 1 }
                    }
                    RowLayout {
                        spacing: 0
                        IconButton {
                            id: findButton
                            iconName: "open"
                            tip: qsTr("Find it on…")
                            onClicked: {
                                findMenu.song = row.modelData;
                                findMenu.popup(findButton, findButton.width - findMenu.width, findButton.height - 4);
                            }
                        }
                        IconButton {
                            iconName: "heart"
                            tint: Theme.accent
                            tip: qsTr("Remove from liked songs")
                            onClicked: Media.removeLiked(row.modelData.index)
                        }
                    }
                }
            }

            ColumnLayout { // nothing matches the search
                anchors.centerIn: parent
                visible: list.count === 0 && !page.none
                spacing: 6
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: list.width - 48
                    elide: Text.ElideRight
                    text: qsTr("No liked song matches “%1”").arg(page.search.trim())
                    textFormat: Text.PlainText
                    color: Theme.text
                    font.pixelSize: Theme.title
                }
                Label { Layout.alignment: Qt.AlignHCenter; text: qsTr("Search by title, artist, album or app."); color: Theme.dim }
            }
            // Nothing liked yet: how to, and the button for it where the player has none.
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(list.width - 40, 460)
                visible: page.none
                spacing: 6
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: Theme.text
                    font.pixelSize: Theme.title
                    text: qsTr("No liked songs yet")
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: Theme.dim
                    text: qsTr("Press the heart on your player to save a song from any app.")
                }
                ThemeButton {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 10
                    visible: !page.canLike
                    primary: true
                    text: qsTr("Add a like button to my player")
                    onClicked: page.addLikeButtonRequested()
                }
            }
        }
    }
}
