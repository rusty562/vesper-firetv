#!/usr/bin/env python3
"""Adds your Fire TV changes to a fresh copy of the official Vesper.

Usage: apply-firetv-changes.py <source folder> [change names to use...]
With no names, every change is tried. Prints "ok <name>", "skip <name>: <why>", or "required <name>: <why>".
Each edit is placed by the official lines around it, not by line number, so it still finds its place when the developer
moves or adds code. A change with an edit that can't be placed for certain is left out whole. The required
ones (fire-tv: Home button, Fire TV Settings, permissions; fork-updates: the in-app updater) can't be left out: then
nothing is written and the exit code is 2.
"""
import json, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ENOUGH = 0.4 # how much of the code around an edit must still be there
TSV = "launcher/tests/texts-to-move.tsv"


def telling(line, s):
    """A line that says something about where it is: it has letters in it and the official file has it only once."""
    line = line.strip()
    return any(c.isalpha() for c in line) and s.count(line) == 1


def score(near, context, tells):
    """How well the official lines next to an edit match, nearest first. Lines in between may be new."""
    total, at = 0, 0
    for want, have in zip(context, near):
        if want.strip() != have: break
        total += 40
    for n, want in enumerate(context):
        for i in range(at, min(at + 4, len(near))):
            if near[i] == want.strip():
                total += (8 >> n) * (3 if tells(want) else 1) * 4 - (i - at) * 3 # right next to it beats a bit further on
                at = i + 1
                break
    return total


def place(lines, e):
    """(start, end) of the lines the edit replaces, or a reason (str) why there's no certain place."""
    s = [l.strip() for l in lines]
    old = [l.strip() for l in e["old"]]
    before, after = e["before"][::-1], e["after"]
    known = {x: telling(x, s) for x in before + after}
    near_up, near_down = {x.strip() for x in before}, {x.strip() for x in after}
    tells = known.get
    above = lambda i: [x for x in s[max(0, i - 24):i][::-1] if x]
    below = lambda i: [x for x in s[i:i + 24] if x]
    spots = []
    if old:
        for i in range(len(s) - len(old) + 1):
            if s[i:i + len(old)] == old:
                spots.append((score(above(i), before, tells) + score(below(i + len(old)), after, tells), i, i + len(old)))
    else:
        for i in range(len(s) + 1):
            if i and not s[i - 1] and i < len(s) and not s[i]: continue
            up, down = above(i), below(i)
            if not (up and up[0] in near_up or down and down[0] in near_down): continue
            spots.append((score(up, before, tells) + score(down, after, tells), i, i))
    if not spots:
        return "the official code there changed"
    best = max(x[0] for x in spots)
    clean = lambda c: [x.strip() for x in c]
    if best < ENOUGH * (score(clean(before), before, tells) + score(clean(after), after, tells)):
        return "too much of the official code around it changed"
    top = [x for x in spots if x[0] == best]
    if len(top) > 1:
        # The same gap counts more than once when it has empty lines in it: then any of them is right.
        lo, hi = top[0][1], top[-1][1]
        if old or any(s[lo:hi]):
            # New official code exactly where this goes: all the lines before it are right above one place, all the
            # lines after it right below the other. Both sides only added something, so keep both, ours second.
            whole_up = above(lo)[:len(before)] == [x.strip() for x in before]
            whole_down = below(hi)[:len(after)] == [x.strip() for x in after]
            two = all(not any(s[lo:x[1]]) or not any(s[x[1]:hi]) for x in top) # apart from empty lines
            if not old and two and whole_up and whole_down:
                return hi, hi
            return "more than one place fits"
        return (hi if e["blank_above"] else lo,) * 2
    return top[0][1], top[0][2]


def main():
    root, data = sys.argv[1], json.load(open(os.path.join(HERE, "changes.json"), encoding="utf-8"))
    everything = list(dict.fromkeys(e["change"] for e in data["edits"]))
    wanted = sys.argv[2:] or everything
    wanted = [n for n in everything if n in wanted or n in data["required"]]
    official, todo = {}, {}
    failed, placed = False, set()
    for name in wanted:
        mine = []
        for e in (x for x in data["edits"] if x["change"] == name):
            path = os.path.join(root, e["file"])
            if e["file"] not in official:
                official[e["file"]] = open(path, encoding="utf-8", newline="").read().split("\n") if os.path.exists(path) else []
            at = place(official[e["file"]], e)
            if isinstance(at, str):
                must = name in data["required"]
                first = next((l.strip() for l in e["new"] if l.strip()), "")
                print(f"{'required' if must else 'skip'} {name}: {at} ({os.path.basename(e['file'])}: {first[:70]})")
                failed |= must
                break
            mine.append((e["file"], at, e["new"]))
        else:
            print(f"ok {name}")
            placed.add(name)
            for f, at, new in mine:
                todo.setdefault(f, []).append((at, new))
    clash = [f for f in data["files"] if os.path.exists(os.path.join(root, f))]
    if clash:
        print(f"required fire-tv: the official version now has its own {os.path.basename(clash[0])}")
        failed = True
    if failed:
        sys.exit(2)
    for f, edits in todo.items():
        lines = official[f]
        for (start, end), new in sorted(edits, key=lambda x: x[0], reverse=True):
            lines[start:end] = new
        open(os.path.join(root, f), "w", encoding="utf-8", newline="").write("\n".join(lines))
    for f in data["files"]:
        os.makedirs(os.path.dirname(os.path.join(root, f)), exist_ok=True)
        shutil.copyfile(os.path.join(HERE, "files", f), os.path.join(root, f))
    tsv = os.path.join(root, TSV)
    text = open(tsv, encoding="utf-8", newline="").read()
    if text and not text.endswith("\n"): text += "\n"
    for t in data["texts"]:
        if t["change"] in placed: text += t["line"] + "\n"
    open(tsv, "w", encoding="utf-8", newline="").write(text)


main()
