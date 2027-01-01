#!/usr/bin/env python3
"""Writes the built-in players (skins/*.neco) from tools/players.

    python3 tools/templates.py                  every player (others in skins/ go away), the lists the
                                                C++ code keeps and the credits in THIRD-PARTY.md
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

ORDER = ["card", "bar", "cover", "controls", "spine", "clock", "poster", "cassette", "tuner", "vu", "deck", "turntable", "sleeve", "chat-noir", "window-cat", "museum",
         "review", "lcd", "teletext", "window", "dusk", "ocean", "lyric-sheet", "subtitle", "lower-third"]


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
    labels = "\n".join('    QT_TRANSLATE_NOOP("Labels", %s),' % q(t) for t in sorted(
        {t for d in players.values() for e in d["elements"] for t in [e["props"].get("text", "")]
         if e["type"] == "text" and "{" not in t and re.search(r"[^\W\d_]{2}", t)}))
    src = new = open(path, encoding="utf-8").read()
    new = re.sub(r"const QStringList kBuiltinOrder = \{.*?\n\};", lambda m: order, new, count=1, flags=re.S)
    new = re.sub(r"(const char \*const kTemplateStrings\[\] = \{\n).*?(\n\};)", lambda m: m.group(1) + strings + m.group(2), new, count=1, flags=re.S)
    new = re.sub(r"(const char \*const kLayerNames\[\] = \{\n).*?(\n\};)", lambda m: m.group(1) + layers + m.group(2), new, count=1, flags=re.S)
    new = re.sub(r"(const char \*const kLabels\[\] = \{[^\n]*\n).*?(\n\};)", lambda m: m.group(1) + labels + m.group(2), new, count=1, flags=re.S)
    if new != src:
        with open(path, "w", encoding="utf-8") as f:
            f.write(new)
        print("updated", os.path.relpath(path, ROOT))


def sync_credits(players, path):
    """Keeps the picture credits in THIRD-PARTY.md in step with every credits.json."""
    def rows(folder, used_in):
        file = os.path.join(ROOT, folder, "credits.json")
        if not os.path.exists(file):
            return []
        with open(file, encoding="utf-8") as f:
            return [dict(r, used_in=r.get("used_in", used_in)) for r in json.load(f)]

    seen, lines = {}, []
    for r in [r for i in ORDER for r in rows("tools/players/art/" + i, players[i]["meta"]["name"])] + rows("qml/engine/samples", ""):
        if r["author"] == "Neco's Miniplayer" or r["licence"].startswith("OFL"):
            continue        # drawn for the app, or typed with one of the typefaces listed above it
        seen.setdefault((r["title"], r["source_url"]), dict(r, used_in=[]))["used_in"].append(r["used_in"])
    for r in sorted(seen.values(), key=lambda r: (r["author"].split()[-1], r["title"])):
        year = ", %s" % r["year"] if r.get("year") else ""
        lines.append("| [%s](%s) | %s%s | %s | %s |" % (r["title"].replace("|", "/"), r["source_url"], r["author"], year,
                                                       r["licence"], "; ".join(dict.fromkeys(r["used_in"]))))
    table = "| Picture | Author | Licence | Where |\n|---|---|---|---|\n" + "\n".join(lines) + "\n"
    with open(path, encoding="utf-8") as f:
        src = f.read()
    new = re.sub(r"(<!-- pictures: written by tools/templates.py -->\n).*?(<!-- /pictures -->)", lambda m: m.group(1) + table + m.group(2), src, flags=re.S)
    assert "<!-- /pictures -->" in new, "THIRD-PARTY.md lost its picture table markers"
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
        for old in set(os.listdir(a.to)) - {n + ".neco" for n in ORDER}:
            if old.endswith(".neco"):
                os.remove(os.path.join(a.to, old))
                print("removed", old)
        sync_cpp(players, os.path.join(ROOT, "src", "core", "skinmanager.cpp"))
        sync_credits(players, os.path.join(ROOT, "THIRD-PARTY.md"))


if __name__ == "__main__":
    main()
