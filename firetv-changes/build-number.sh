#!/bin/bash
# The version of a Fire TV build, the same on the Mac and on GitHub. Prints "<name> <code>", such as "1.9.0.133 109000133".
# Usage: build-number.sh <source folder> <official commit>
# The build number is 100 + the official commits so far + the "revision" in changes.json, which
# save-firetv-changes.py raises each time. So a new official version, an official fix without a new version, and a
# change of yours each give a higher number, and the TV sees an update.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
official="$(git -C "$1" show "$2:launcher/AndroidManifest.xml" | sed -n 's/.*android:versionName="\([^"]*\)".*/\1/p')"
[[ "$official" =~ ^([0-9]{1,2})\.([0-9]{1,2})\.([0-9]{1,2})$ ]] || { echo "the official version is \"$official\", a test version or a new kind of number" >&2; exit 1; }
core=$(( 10#${BASH_REMATCH[1]} * 10000 + 10#${BASH_REMATCH[2]} * 100 + 10#${BASH_REMATCH[3]} ))
commits="$(git -C "$1" rev-list --count "$2")"
revision="$(python3 -I -c 'import json, sys; print(int(json.load(open(sys.argv[1], encoding="utf-8"))["revision"]))' "$here/changes.json")"
build=$(( 100 + commits + revision ))
[ "$build" -le 9999 ] && [ "$core" -le 209999 ] || { echo "the build number no longer fits" >&2; exit 1; }
echo "$official.$build $(( core * 10000 + build ))"
