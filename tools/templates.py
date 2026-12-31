#!/usr/bin/env python3
"""Writes the built-in players (skins/*.neco) from tools/players.

    python3 tools/templates.py                  every player, and the lists the C++ code keeps
    python3 tools/templates.py cassette lcd     only these
    python3 tools/templates.py --to folder …    into another folder

ORDER is the order of the gallery. A new player is a file in tools/players (see kit.py), its
pictures in tools/players/art/<name>/ and its line here.
"""
import argparse
import importlib
import json
import os
import re
import sys

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
sys.path.insert(0, os.path.join(ROOT, "tools"))

ORDER = ["cassette", "tuner", "vu", "dusk", "ocean", "teletext", "window"]


def load(name):
    id_, data = importlib.import_module("players." + name.replace("-", "_")).PLAYER
    assert id_ == name, "%s defines %s" % (name, id_)
    return data


def write(data, path):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
        f.write("\n")


def sync_cpp(players, path):
    """Keeps src/core/skinmanager.cpp in step: the gallery order, and the players' names,
    descriptions and layer names marked for translation."""
    def q(s):
        return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

    rows = [ORDER[i:i + 4] for i in range(0, len(ORDER), 4)]
    order = "const QStringList kBuiltinOrder = {\n" + "\n".join(
        "    " + ", ".join("QStringLiteral(%s)" % q(i) for i in row) + "," for row in rows) + "\n};"
    strings = "\n".join('    QT_TRANSLATE_NOOP("Templates", %s),' % q(players[i]["meta"][k]) for i in ORDER for k in ("name", "description"))
    layers = "\n".join('    QT_TRANSLATE_NOOP("Layers", %s),' % q(n) for n in sorted({e["name"] for d in players.values() for e in d["elements"]}))
    src = new = open(path, encoding="utf-8").read()
    new = re.sub(r"const QStringList kBuiltinOrder = \{.*?\n\};", lambda m: order, new, count=1, flags=re.S)
    new = re.sub(r"(const char \*const kTemplateStrings\[\] = \{\n).*?(\n\};)", lambda m: m.group(1) + strings + m.group(2), new, count=1, flags=re.S)
    new = re.sub(r"(const char \*const kLayerNames\[\] = \{\n).*?(\n\};)", lambda m: m.group(1) + layers + m.group(2), new, count=1, flags=re.S)
    if new != src:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new)
        print("updated", os.path.relpath(path, ROOT))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("names", nargs="*")
    ap.add_argument("--to", default=os.path.join(ROOT, "skins"))
    a = ap.parse_args()
    os.makedirs(a.to, exist_ok=True)
    players = {n: load(n) for n in a.names or ORDER}
    for n, data in players.items():
        path = os.path.join(a.to, n + ".neco")
        write(data, path)
        print("%-16s %4d KB  %d layers" % (n, os.path.getsize(path) // 1024, len(data["elements"])))
    if not a.names and a.to == os.path.join(ROOT, "skins"):
        sync_cpp(players, os.path.join(ROOT, "src", "core", "skinmanager.cpp"))


if __name__ == "__main__":
    main()
