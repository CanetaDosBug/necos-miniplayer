import QtQuick
import QtWebEngine
import "Schema.js" as Schema

// Real HTML + CSS (Chromium engine): paste components from sites like uiverse.io.
// For safety it runs WITHOUT JavaScript and without network or file access: HTML and CSS only
// (CSS animations, conic-gradient, filters, pseudo-elements… all work).
// Loaded only when a player uses this element, because Chromium needs more memory.
Item {
    id: root
    property var host
    anchors.fill: parent

    readonly property var el: host ? host.el : null
    readonly property var now: host ? host.now : null
    readonly property var p: el && el.props ? el.props : ({})
    function v(key) {
        const x = p[key];
        return x === undefined || x === null ? Schema.def("html", key) : x;
    }

    function escapeHtml(s) {
        return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
    }
    function cssColor(c) {
        return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a.toFixed(3) + ")";
    }
    function cssString(s) {
        return "\"" + String(s).replace(/\\/g, "\\\\").replace(/"/g, "\\\"").replace(/\n/g, " ") + "\"";
    }

    // The document only changes when the song changes (text/colors) or when you edit — never per frame.
    readonly property string doc: {
        let html = String(v("html")), css = String(v("css"));
        let vars = "";
        if (now) {
            if (v("template"))
                html = html.replace(/\{(title|artist|album|player)\}/g, (m, k) => escapeHtml(now[k === "player" ? "playerName" : k] || ""));
            vars = "--cover-main:" + cssColor(now.main) + ";--cover-second:" + cssColor(now.second)
                 + ";--cover-dark:" + cssColor(now.dark) + ";--cover-light:" + cssColor(now.light)
                 + ";--cover-text:" + cssColor(now.textColor) + ";--title:" + cssString(now.title)
                 + ";--artist:" + cssString(now.artist) + ";";
        }
        return "<!doctype html><html><head><meta charset=\"utf-8\"><style>"
            + ":root{" + vars + "}"
            + "html,body{margin:0;padding:0;width:100%;height:100%;overflow:hidden;background:transparent!important}"
            + "body{" + (v("center") ? "display:flex;align-items:center;justify-content:center;" : "") + "zoom:" + v("zoom") + "}"
            + "\n" + css + "\n</style></head><body>" + html + "</body></html>";
    }
    onDocChanged: reload.restart()

    Timer {
        id: reload
        interval: 150
        onTriggered: web.loadHtml(root.doc, "file:///necos-miniplayer/skin/")
    }

    WebEngineView {
        id: web
        anchors.fill: parent
        enabled: root.v("interactive") && !(root.host && root.host.editMode)
        backgroundColor: "transparent"
        settings.javascriptEnabled: false
        settings.localContentCanAccessRemoteUrls: false
        settings.localContentCanAccessFileUrls: false
        settings.showScrollBars: false
        settings.pluginsEnabled: false
        settings.focusOnNavigationEnabled: false
        settings.playbackRequiresUserGesture: true
        settings.printElementBackgrounds: true
        onNavigationRequested: (request) => {
            // Links go nowhere: the player never turns into a browser.
            if (request.navigationType === WebEngineNavigationRequest.LinkClickedNavigation)
                request.reject();
        }
        Component.onCompleted: loadHtml(root.doc, "file:///necos-miniplayer/skin/")
    }
}
