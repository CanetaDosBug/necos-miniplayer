import QtQuick
import QtWebEngine
import "Schema.js" as Schema
import "HtmlEscape.js" as Escape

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

    // Where the document "lives": a made-up local folder, so nothing relative reaches the network.
    readonly property string baseUrl: "file:///necos-miniplayer/skin/"

    // The document only changes when the song changes (text/colors) or when you edit — never per frame.
    readonly property string doc: {
        let html = String(v("html")), css = String(v("css"));
        let vars = "";
        if (now) {
            if (v("template"))
                html = html.replace(/\{(title|artist|album|player)\}/g, (m, k) => Escape.html(now[k === "player" ? "playerName" : k] || ""));
            vars = "--cover-main:" + Escape.cssColor(now.main) + ";--cover-second:" + Escape.cssColor(now.second)
                 + ";--cover-dark:" + Escape.cssColor(now.dark) + ";--cover-light:" + Escape.cssColor(now.light)
                 + ";--cover-text:" + Escape.cssColor(now.textColor) + ";--title:" + Escape.cssString(now.title)
                 + ";--artist:" + Escape.cssString(now.artist) + ";";
        }
        return "<!doctype html><html><head><meta charset=\"utf-8\"><style>"
            + ":root{" + vars + "}"
            + "html,body{margin:0;padding:0;width:100%;height:100%;overflow:hidden;background:transparent!important}"
            + "body{" + (v("center") ? "display:flex;align-items:center;justify-content:center;" : "") + "zoom:" + v("zoom") + "}"
            + "\n" + css + "\n</style></head><body>" + html + "</body></html>";
    }
    onDocChanged: reload.restart()
    // Out of sight (this layer, or the whole player) it waits: a new song would only make Chromium
    // draw for nobody.
    readonly property bool seen: visible && !(now && now.frozen)
    property bool stale: false
    onSeenChanged: if (seen && stale) web.show()

    Timer {
        id: reload
        interval: 150
        onTriggered: { if (root.seen) web.show(); else root.stale = true; }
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
        // The player never turns into a browser: the only navigation let through is the document
        // this element loads itself (it arrives as a data: URL or as the base URL, in the main
        // frame, right after show()). Links, forms, <meta http-equiv="refresh"> and iframes
        // pointing anywhere are refused.
        property bool ownLoadPending: false
        function show() {
            ownLoadPending = true;
            root.stale = false;
            loadHtml(root.doc, root.baseUrl);
        }
        onNavigationRequested: (request) => {
            const url = String(request.url);
            if (ownLoadPending && request.isMainFrame && (url.startsWith("data:") || url === root.baseUrl))
                ownLoadPending = false;
            else
                request.reject();
        }
        // (if Chromium didn't ask about our own load, nothing else may use the pass)
        onLoadingChanged: (info) => {
            if (info.status !== WebEngineView.LoadStartedStatus)
                ownLoadPending = false;
        }
        Component.onCompleted: show()
    }
}
