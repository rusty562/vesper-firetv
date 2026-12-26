#!/usr/bin/env python3
"""Writes changes.json and files/ from the fork's source: everything that differs from the official version.

Usage: save-firetv-changes.py <source folder> <official commit> [fork commit, default HEAD]
Only needed after the Fire TV code itself was edited in the source (Claude does this). Updates don't need it.
It raises "revision", so the result counts as a newer build. The TVs get it once this folder is pushed to GitHub.
"""
import difflib, json, os, shutil, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
J = "launcher/src/com/vesper/home/"
TSV = "launcher/tests/texts-to-move.tsv"
CONTEXT = 4


def change_of(path, new):
    """Which named change an edit belongs to. Anything not named here is part of "fire-tv", the required core."""
    text = "\n".join(new)
    if path == J + "HomeActivity.java":
        if "sourceBadge" in text: return "source-badge"
        if "fitWideIcon" in text: return "wide-icons"
        if "preferNuvioCopy" in text: return "prefer-nuvio"
    if path == J + "Nuvio.java":
        return "watch-next-log" if "VesperDiag" in text else "bulk-stamps"
    if path in (J + "Updater.java", J + "Http.java"):
        return "fork-updates" # "Check for updates" looks at the fork's own builds
    if path in (J + "SettingsActivity.java", J + "PhoneSetup.java"):
        return "settings-pages" # shortcuts, close apps, clear caches, IP address: their code is one block
    return "fire-tv"


def main():
    root, base = sys.argv[1], sys.argv[2]
    head = sys.argv[3] if len(sys.argv) > 3 else "HEAD"
    git = lambda *a: subprocess.run(["git", "-C", root, *a], check=True, capture_output=True).stdout
    show = lambda rev, p: git("show", f"{rev}:{p}").decode("utf-8")
    edits, texts, added = [], [], []
    for row in git("diff", "--no-renames", "--name-status", base, head).decode().splitlines():
        kind, path = row.split("\t", 1)
        if kind == "A":
            added.append(path)
            continue
        if kind != "M":
            sys.exit(f"can't save this kind of change yet: {row}")
        a, b = show(base, path).split("\n"), show(head, path).split("\n")
        if path == TSV:
            left = list(a)
            for l in b:
                if l in left: left.remove(l)
                else: texts.append({"change": "watch-next-log" if "\tNuvio." in l else "fire-tv", "line": l})
            if [l for l in left if l]:
                sys.exit("lines were taken out of texts-to-move.tsv: not supported")
            continue
        for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
            if op == "equal": continue
            edits.append({"change": change_of(path, b[j1:j2]), "file": path,
                          "before": [l for l in a[:i1] if l.strip()][-CONTEXT:], "old": a[i1:i2], "new": b[j1:j2],
                          "after": [l for l in a[i2:] if l.strip()][:CONTEXT],
                          "blank_above": i1 > 0 and not a[i1 - 1].strip()})
    old = os.path.join(HERE, "changes.json")
    revision = json.load(open(old, encoding="utf-8")).get("revision", 0) + 1 if os.path.exists(old) else 1
    shutil.rmtree(os.path.join(HERE, "files"), ignore_errors=True)
    for path in added:
        to = os.path.join(HERE, "files", path)
        os.makedirs(os.path.dirname(to), exist_ok=True)
        open(to, "wb").write(git("show", f"{head}:{path}"))
    json.dump({"revision": revision, "required": ["fire-tv", "fork-updates"], "files": sorted(added), "edits": edits, "texts": texts},
              open(os.path.join(HERE, "changes.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    names = [e["change"] for e in edits]
    print("saved:", ", ".join(f"{n} ({names.count(n)})" for n in dict.fromkeys(names)), f"and {len(added)} files of its own; revision {revision}")
    print("To put it on the TVs without the Mac: commit and push this folder to GitHub (rusty562/vesper-firetv).")


main()
