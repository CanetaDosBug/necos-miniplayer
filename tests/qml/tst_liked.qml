import QtQuick
import QtTest
import Necos

// The liked songs page while there are none: how to like one, and nothing that does nothing.
TestCase {
    id: tc
    name: "Liked"
    width: 900
    height: 600
    visible: true
    when: windowShown

    Component {
        id: pageComp
        LikedPage { width: 900; height: 600 }
    }
    SignalSpy { id: addSpy; signalName: "addLikeButtonRequested" }

    function button(item, text) { return item.text === text && item.clicked ? item : Array.from(item.children).reduce((hit, c) => hit || button(c, text), null); }

    function test_nothingLikedYet() {
        const used = Skins.activeSkinId;
        Skins.activeSkinId = "builtin:card"; // it has a heart
        const page = createTemporaryObject(pageComp, tc), add = button(page, "Add a like button to my player");
        verify(page.none);
        verify(!button(page, "Export .csv…").visible);
        verify(!add.visible);
        Skins.activeSkinId = "builtin:bar"; // it has none
        verify(add.visible);
        addSpy.target = page;
        add.clicked();
        compare(addSpy.count, 1);
        Skins.activeSkinId = used;
    }
}
