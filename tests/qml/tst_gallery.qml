import QtQuick
import QtTest
import Necos

// The gallery: what is on the shelf and what you can do with it.
TestCase {
    id: tc
    name: "Gallery"
    width: 1100
    height: 760
    visible: true
    when: windowShown

    QtObject {
        id: toastStub
        property string last
        property bool lastError
        function show(msg, err) { last = msg; lastError = !!err; }
    }
    // Answers nothing by itself: the test does.
    QtObject {
        id: confirmStub
        property var asked: []
        function ask(msg, opts, yes, no) { asked = asked.concat([{ text: msg, yesText: opts.yes, yes: yes }]); }
    }
    Component {
        id: galleryComp
        Gallery {
            width: 1100
            height: 760
            toast: toastStub
            confirm: confirmStub
        }
    }
    Component {
        id: confirmComp
        ConfirmDialog {}
    }

    function playerJson(name) {
        return JSON.stringify({ format: "necos-miniplayer-skin", version: 1, meta: { name: name }, canvas: { width: 200, height: 80 },
                                assets: {}, elements: [{ type: "text", x: 10, y: 10, w: 150, h: 30, props: { text: "hi" } }] });
    }
    function has(id) { return Skins.listSkins().some(s => s.id === id); }

    // Where there is no trash (some disks; here, always: tests don't fill yours), it says so and
    // deletes for good only after asking again.
    function test_deleteWithoutATrash() {
        const id = Skins.saveSkin(playerJson("Unwanted"));
        const g = createTemporaryObject(galleryComp, tc);
        confirmStub.asked = [];
        g.removeSkin(id, "Unwanted");
        compare(confirmStub.asked.length, 1);
        compare(confirmStub.asked[0].yesText, "Move to trash");
        verify(has(id));
        confirmStub.asked[0].yes();
        compare(confirmStub.asked.length, 2);
        verify(confirmStub.asked[1].text.includes("couldn't be moved to the trash"));
        compare(confirmStub.asked[1].yesText, "Delete for good");
        verify(has(id)); // nothing is gone before the second yes
        confirmStub.asked[1].yes();
        verify(!has(id));
        compare(toastStub.last, "Deleted");
        verify(!toastStub.lastError);
    }

    // A yes can lead to the next question in the same dialog.
    function test_askingAgainFromAnAnswer() {
        const d = createTemporaryObject(confirmComp, tc);
        const answers = [];
        d.ask("First?", { yes: "Yes" }, () => {
            answers.push(1);
            d.ask("Second?", { yes: "Sure" }, () => answers.push(2));
        });
        tryVerify(() => d.opened);
        findButton(d, "Yes").clicked();
        tryVerify(() => d.opened && d.message === "Second?");
        findButton(d, "Sure").clicked();
        compare(answers, [1, 2]);
        tryVerify(() => !d.visible);
    }
    function findButton(d, text) {
        const walk = item => {
            if (item.text === text && item.clicked) return item;
            for (const c of item.children) {
                const hit = walk(c);
                if (hit) return hit;
            }
            return null;
        };
        return walk(d.contentItem);
    }
}
