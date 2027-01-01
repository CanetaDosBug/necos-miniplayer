"""Run with python3 tests/test_render.py build/necos-miniplayer."""
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import time
import unittest


ROOT = Path(__file__).resolve().parent.parent
PLAYER = ROOT / "skins" / "sleeve.neco"


class RenderTests(unittest.TestCase):
    binary = ROOT / "build" / "necos-miniplayer"

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.home = Path(folder.name)

    def render(self, *args, scale="1", player=PLAYER):
        env = dict(os.environ, HOME=str(self.home), QT_QPA_PLATFORM="offscreen",
                   QT_SCALE_FACTOR=scale, QT_QUICK_BACKEND="software", NECO_NO_WEB="1", DBUS_SESSION_BUS_ADDRESS="disabled:")
        for key in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"):
            env[key] = str(self.home / key)
        return subprocess.run([self.binary, "--render", player, *args], env=env, timeout=90)

    def test_ends_cleanly_when_told_to(self):
        """Logging out sends SIGTERM: it has to save and tidy up as it does on Quit."""
        if not sys.platform.startswith("linux"):
            self.skipTest("signals")
        conf = self.home / "XDG_CONFIG_HOME" / "necos-miniplayer"
        conf.mkdir(parents=True)
        (conf / "necos-miniplayer.conf").write_text("[app]\nwelcomed=true\n[updates]\ncheck=false\n[bridge]\nenabled=false\n[stream]\nenabled=true\n")
        run = self.home / "run"
        run.mkdir(mode=0o700)
        env = dict(os.environ, HOME=str(self.home), QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software", NECO_NO_WEB="1",
                   DBUS_SESSION_BUS_ADDRESS="disabled:", XDG_RUNTIME_DIR=str(run))
        for key in ("XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME"):
            env[key] = str(self.home / key)
        app = subprocess.Popen([self.binary], env=env)
        self.addCleanup(app.kill)
        time.sleep(3)
        self.assertIsNone(app.poll(), "it runs")
        app.terminate()
        self.assertEqual(app.wait(20), 0)

    def test_duplicate_output(self):
        other = self.home / PLAYER.name
        other.write_bytes(PLAYER.read_bytes())
        out = self.home / "out"
        out.mkdir()
        self.assertEqual(self.render("--render", other, "--out", out).returncode, 1)
        self.assertEqual(list(out.iterdir()), [])

    def test_pixel_display_in_other_alphabets(self):
        """Letters the font of a pixel display lacks are made of the same dots, not of the system's smooth curves."""
        player, out = self.home / "display.neco", self.home / "display.ppm"
        player.write_text(json.dumps({"format": "necos-miniplayer-skin", "version": 3, "meta": {"name": "Display"}, "canvas": {"width": 300, "height": 40}, "elements": [
            {"type": "shape", "name": "Glass", "x": 0, "y": 0, "w": 300, "h": 40, "props": {"color": "#000000"}},
            {"type": "text", "name": "Title", "x": 0, "y": 0, "w": 300, "h": 40, "props": {"text": "{title}", "font": "Departure Mono", "size": 22, "color": "#ffffff"}}]}))
        pictures = set()
        for title in ("ラグトレイン 稲葉曇", "ブレインロ 한글 爱愛"):
            self.assertEqual(self.render("--out", out, "--song", title, player=player).returncode, 0)
            dots = out.read_bytes().split(b"\n255\n", 1)[1]
            self.assertEqual({dots[i:i + 3] for i in range(0, len(dots), 3)}, {b"\0\0\0", b"\xff\xff\xff"}, "lit or not, nothing in between")
            pictures.add(dots)
        self.assertEqual(len(pictures), 2, "letters, and not the same box for each")

    def test_percent_in_sequence_name(self):
        out = self.home / "100%1.png"
        self.assertEqual(self.render("--out", out, "--frames", "2").returncode, 0)
        self.assertEqual(sorted(p.name for p in self.home.glob("*.png")), ["100%1-000.png", "100%1-001.png"])

    def test_physical_pixel_limit(self):
        out = self.home / "large.png"
        self.assertEqual(self.render("--out", out, "--size", "4000x52", "--scale", "2", scale="1.5").returncode, 0)
        width, height = struct.unpack(">II", out.read_bytes()[16:24])
        self.assertLessEqual(width, 8192)
        self.assertGreaterEqual(width, 8190)
        self.assertAlmostEqual(height, width * 52 / 4000, delta=2)


if __name__ == "__main__":
    if len(sys.argv) > 1:
        RenderTests.binary = Path(sys.argv.pop(1)).resolve()
    unittest.main()
