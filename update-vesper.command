#!/bin/bash
# Updates your Fire TV fork of Vesper to the newest official version and installs it on the Firestick.
# Double-click in Finder. Your settings stay. If anything goes wrong, nothing on the Firestick changes.
# How: it takes the official version fresh, then adds your changes on top (firetv-changes/). An extra that no longer
# fits is left out and named at the end; the rest of the update still goes in. The Fire TV core (Home button, Fire TV
# Settings, permissions, updates from your own builds) is never left out: if that doesn't fit, the update stops and
# nothing changes. GitHub runs this same script every day (.github/workflows/update.yml) for updates without the Mac.
#
# Options:  NO_INSTALL=1  build only      REBUILD=1  rebuild and reinstall even if already up to date
#           FIRESTICK=<ip>:5555  use this Fire TV instead of searching (for example the Cube)

ROOT="$(cd "$(dirname "$0")" && pwd)"
[ -n "$NO_INSTALL" ] || . "$ROOT/find-firestick.sh" || { echo "find-firestick.sh is missing from this folder."; exit 1; }
CODE="$ROOT/src/fork16"
OUT="$ROOT/firetv-build"
export JAVA_HOME="${VESPER_JAVA:-/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home}"
export PATH="$JAVA_HOME/bin:/opt/homebrew/bin:$PATH"
export ANDROID_HOME="${VESPER_SDK:-/opt/homebrew/share/android-commandlinetools}"
export BUILD_TOOLS=34.0.0

finish() { echo; read -r -p "Press Return to close." _ 2>/dev/null; exit "${1:-0}"; }
fail() { echo; echo "STOPPED: $1"; finish 1; }
version() { sed -n 's/.*android:versionName="\([^"]*\)".*/\1/p' "$CODE/launcher/AndroidManifest.xml"; }
git_me() { git -c user.name=local -c user.email=local@localhost "$@"; }

# These four files run on your Mac during a build, next to your signing key. These are the versions that
# were checked when your fork was made; if the developer changes one, the update waits for a human to read it.
SCRIPTS_OK="d8275e93be83d0586a8463ef322be3ce11e82bca3469f234853731a7906e9383  launcher/build.sh
cb0a399b80d17bc744589c49a337e476e6fce53981fbf59977273decacfff10b  launcher/sign.sh
590468f6f5895853f7a46a92df015ff2cab4752724e8f83d727e0bf600d6a218  launcher/strip_mp.py
c2367348c537f281e396bd880f1319dd7e76a33d955c497db0934de31d5d3151  launcher/strings_check.py"

CHANGES="$ROOT/firetv-changes"
APPLY="$CHANGES/apply-firetv-changes.py"

[ -d "$CODE" ] || fail "Can't find the source folder. Keep this script inside 'Vesper Fire TV fork'."
[ -f "$APPLY" ] && [ -f "$CHANGES/changes.json" ] || fail "Can't find the 'firetv-changes' folder next to this script."
[ -f "$OUT/local.keystore" ] || fail "Your signing key (firetv-build/local.keystore) is missing."
[ -x "$JAVA_HOME/bin/java" ] && [ -d "$ANDROID_HOME/build-tools/$BUILD_TOOLS" ] || fail "The Java or Android build tools aren't installed any more."
cd "$CODE" || fail "Can't open the source folder."
# The source is replaced on every update, so anything edited there and not yet saved to firetv-changes would be lost.
saved="$OUT/source-commit"   # the source commit this script (or Claude, after saving the changes) left behind
[ -z "$(git status --porcelain)" ] && [ "$(cat "$saved" 2>/dev/null)" = "$(git rev-parse HEAD)" ] ||
  fail "The source was edited, and that isn't saved in 'firetv-changes' yet. Ask Claude to save it first."

echo "Your version: $(version)"
echo "Checking the official Vesper for updates..."
git fetch -q origin main || fail "Couldn't reach GitHub. Check the internet connection."

numbers="$("$CHANGES/build-number.sh" "$CODE" origin/main 2>&1)" || fail "Can't number this build: $numbers."
export VERSION_NAME="${numbers% *}" VERSION_CODE="${numbers#* }"   # build.sh puts these in the app
new="$OUT/VesperHome-FireTV.apk"
built="$OUT/built-key"   # what VesperHome-FireTV.apk was built from: the official version and your changes
key="$(git rev-parse origin/main) $(cd "$CHANGES" && find changes.json files apply-firetv-changes.py build-number.sh -type f | LC_ALL=C sort | xargs shasum -a 256 | shasum -a 256 | cut -c1-64)"
if [ -z "$REBUILD" ] && [ -f "$new" ] && [ "$(cat "$built" 2>/dev/null)" = "$key" ]; then
  echo "The last build is already the newest official version with your changes."
  skip_build=1
fi

if [ -z "$skip_build" ]; then
# Checked on the new version before any of it is used.
if [ "$(for f in launcher/build.sh launcher/sign.sh launcher/strip_mp.py launcher/strings_check.py; do echo "$(git show "origin/main:$f" | shasum -a 256 | cut -c1-64)  $f"; done)" != "$SCRIPTS_OK" ]; then
  fail "The developer changed the build scripts. Ask Claude to check them before updating."
fi

before="$(git rev-parse HEAD)"
fresh() { git checkout -q -f -- . && git clean -fdq -- launcher/src launcher/tests launcher/res launcher/translations; }
undo() { fresh; git checkout -q -f -B firetv "$before"; }
trap 'undo; exit 1' INT TERM

echo "Taking the new official version fresh..."
git checkout -q -f -B firetv origin/main || { undo; fail "Couldn't switch to the new version."; }
cp "$OUT/local.keystore" launcher/local.keystore
log="$(mktemp)"
jar="$ANDROID_HOME/platforms/android-30/android.jar"

# Fresh official source + the named changes (the core always), built and checked. Returns 0 when it all passes.
try() {
  fresh
  python3 -I "$APPLY" "$CODE" "$@" >/dev/null || return 1
  # The redirect to your own builds is in Http.get: it only counts while the updater asks through that
  grep -qF 'Http.get(RELEASE_API)' launcher/src/com/vesper/home/Updater.java ||
    { echo "The in-app updater no longer asks GitHub through Http.get, so it would look at the official builds." >"$log"; return 1; }
  launcher/build.sh >"$log" 2>&1 || return 1
  rm -rf launcher/build/test-classes && mkdir -p launcher/build/test-classes
  { javac -cp "launcher/build/classes:$jar" -d launcher/build/test-classes launcher/tests/RefreshRegression.java &&
    java -cp "launcher/build/test-classes:launcher/build/classes:$jar" com.vesper.home.RefreshRegression; } >>"$log" 2>&1
}

echo "Adding your changes on top..."
report="$(python3 -I "$APPLY" "$CODE" 2>&1)" || {
  echo "$report" | sed -n 's/^required /  - /p'
  undo
  fail "The developer rewrote code the Fire TV core needs. Nothing was changed. Ask Claude to fit it to the new version."
}
fits=($(echo "$report" | sed -n 's/^ok //p'))
skipped="$(echo "$report" | sed -n 's/^skip //p')"

echo "Building $VERSION_NAME with your changes, and running Vesper's own checks..."
kept=("${fits[@]}")
if ! try "${kept[@]}"; then
  # Something no longer builds or passes. Find which of your changes still do, one at a time.
  echo "Not everything fits the new version. Finding which of your changes still work (a few minutes)..."
  if ! try fire-tv; then
    tail -15 "$log"; undo
    fail "The new version doesn't work with the Fire TV core yet. Nothing was changed. Ask Claude to look."
  fi
  kept=(fire-tv)
  for c in "${fits[@]}"; do
    case "$c" in fire-tv|fork-updates) continue ;; esac   # the core, always in
    if try "${kept[@]}" "$c"; then kept+=("$c"); else skipped+=$'\n'"$c: doesn't build or pass Vesper's checks with the new version"; fi
  done
  if ! try "${kept[@]}"; then tail -15 "$log"; undo; fail "The final build failed. Nothing was changed. Ask Claude to look."; fi
fi
skipped="$(echo "$skipped" | sed '/^$/d')"

git add -A && git_me commit -q --allow-empty -m "Fire TV changes on Vesper $VERSION_NAME: ${kept[*]}" || { undo; fail "Couldn't save the merged source."; }
trap - INT TERM
git rev-parse HEAD >"$saved"
[ -f "$new" ] && ! cmp -s "$new" launcher/build/VesperHome.apk && cp "$new" "$OUT/VesperHome-FireTV-previous.apk"
cp launcher/build/VesperHome.apk "$new"
echo "$key" >"$built"
printf '%s' "$skipped" >"$OUT/left-out"
echo "Built $VERSION_NAME."
fi
skipped="$(cat "$OUT/left-out" 2>/dev/null)"

summary() {
  [ -n "$skipped" ] || return 0
  echo
  echo "LEFT OUT of this version (everything else is updated):"
  echo "$skipped" | sed 's/^/  - /'
  echo "  When convenient, ask Claude to bring these back."
}

[ -z "$NO_INSTALL" ] || { summary; echo "Not installing (NO_INSTALL)."; finish 0; }

if ! find_firestick; then
  echo "Couldn't find the Firestick (is it on, on this Wi-Fi, with ADB debugging on?)."
  echo "The update is built. To install it once the Firestick is reachable, run this script again."
  finish 1
fi

# Is the Firestick already running this build? The same file, or the same build number or a higher one: GitHub's copy
# of a build, which the Firestick installed by itself, has the same number but isn't byte for byte the same file.
on_firestick() {
  local path sum installed
  path="$(adb -s "$FIRESTICK" shell pm path com.vesper.home 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' | head -1)"
  [ -n "$path" ] || return 1
  sum="$(adb -s "$FIRESTICK" shell sha256sum "$path" 2>/dev/null | awk '{print $1}')"
  [ "$sum" = "$(shasum -a 256 "$new" | awk '{print $1}')" ] && return 0
  installed="$(adb -s "$FIRESTICK" shell dumpsys package com.vesper.home 2>/dev/null | sed -n 's/.*versionCode=\([0-9]*\).*/\1/p' | head -1)"
  [ -n "$installed" ] && [ "$installed" -ge "$VERSION_CODE" ]
}
if [ -z "$REBUILD" ] && on_firestick; then
  echo "The Firestick at $FIRESTICK already has this version ($VERSION_NAME). Nothing to do."
  summary
  finish 0
fi
echo "Installing on the Firestick at $FIRESTICK..."
adb -s "$FIRESTICK" install -r "$new" || fail "The Firestick refused the install. Your old version is still there."

# Record what's new, once per official update that actually reached the Firestick.
logged="$OUT/last-logged-commit"
latest="$(git rev-parse origin/main)"
previous="$(cat "$logged" 2>/dev/null)"
if [ -n "$previous" ] && [ "$previous" != "$latest" ]; then
  if python3 -I "$ROOT/src/changelog-entry.py" "$CODE" "$previous" "$latest" "$ROOT/CHANGELOG-FireTV.md"; then
    echo "$latest" >"$logged"
    # Say what was left out.
    [ -n "$skipped" ] && python3 -I - "$ROOT/CHANGELOG-FireTV.md" "$skipped" <<'PY'
import sys
path, files = sys.argv[1], sys.argv[2].split("\n")
text = open(path, encoding="utf-8").read()
marker = text.index("\n## ", text.index("<!-- updates:"))  # the entry just written
end = text.find("\n## ", marker + 1)
end = len(text) if end < 0 else end
note = "- Left out, no longer fits the official code: " + "; ".join(files) + "\n"
open(path, "w", encoding="utf-8").write(text[:end].rstrip("\n") + "\n" + note + text[end:])
PY
  else
    echo "Note: couldn't update CHANGELOG-FireTV.md (the update itself is fine)."
  fi
fi
sleep 3
adb -s "$FIRESTICK" shell input keyevent KEYCODE_HOME
echo
echo "Done. The Firestick is now on Vesper $VERSION_NAME."
summary
echo "Quick check with the remote: Home button, Fire TV Settings, and Close background apps."
finish 0
