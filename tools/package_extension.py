#!/usr/bin/env python3
"""Build Chrome and Firefox store ZIPs without changing the unpacked extension."""

import json
import re
from html.parser import HTMLParser
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "extension"


class Popup(HTMLParser):
    def __init__(self):
        super().__init__()
        self.files = []

    def handle_starttag(self, tag, attrs):
        for key, value in attrs:
            if key in ("src", "href") and value and not value.startswith("#"):
                self.files.append(value)


def resources(manifest):
    action = manifest["action"]
    paths = [*manifest["icons"].values(), *action["default_icon"].values(),
             action["default_popup"], manifest["background"]["service_worker"],
             *manifest["background"]["scripts"]]
    for script in manifest["content_scripts"]:
        paths.extend(script.get("js", []))
        paths.extend(script.get("css", []))
    for locale in ("en", "pt_BR", manifest["default_locale"]):
        paths.append(f"_locales/{locale}/messages.json")

    # Only ship referenced resources. Resolve popup paths relative to the file using them.
    files = {}
    while paths:
        path = (SOURCE / paths.pop()).resolve()
        name = path.relative_to(SOURCE).as_posix()
        if name in files:
            continue
        if not path.is_file():
            raise SystemExit(f"Missing extension file: {name}")
        files[name] = path.read_bytes()
        if path.suffix == ".html":
            popup = Popup()
            popup.feed(files[name].decode())
            paths.extend(path.parent / ref for ref in popup.files)
        elif path.suffix == ".css":
            for ref in re.findall(r"""url\(\s*["']?([^"')\s]+)""", files[name].decode()):
                if not ref.startswith(("data:", "#")):
                    paths.append(path.parent / ref)
    return files


def package():
    manifest = json.loads((SOURCE / "manifest.json").read_text(encoding="utf-8"))
    files = resources(manifest)
    dist = ROOT / "dist"
    dist.mkdir(exist_ok=True)
    for browser in ("chrome", "firefox"):
        target = manifest.copy()
        key = "service_worker" if browser == "chrome" else "scripts"
        target["background"] = {key: manifest["background"][key]}
        if browser == "chrome":
            del target["browser_specific_settings"]
        else:
            # The store build uses Firefox's built-in data transmission consent.
            gecko = manifest["browser_specific_settings"]["gecko"]
            target["browser_specific_settings"] = {"gecko": {**gecko, "strict_min_version": "140.0"}}
        files["manifest.json"] = (json.dumps(target, indent=2) + "\n").encode()
        output = dist / f"necos-extension-{browser}-{manifest['version']}.zip"
        with ZipFile(output, "w") as archive:
            for name in sorted(files):
                info = ZipInfo(name)
                info.external_attr = 0o100644 << 16
                archive.writestr(info, files[name], compress_type=ZIP_DEFLATED)
        print(output)


if __name__ == "__main__":
    package()
