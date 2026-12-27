#!/bin/sh
# Has a release-built Alma update itself on macOS, in a temporary folder:
#
#   scripts/update-e2e-mac.sh <dir> <from> <feed> <to>
#
# <dir> holds alma-<from>-mac-arm64.zip, a release's update zip; <feed> is
# the base URL of a feed that offers <to>. The installed copy runs
# `Alma --self-test --update <feed>`, the app's own updater: it reads the
# feed, downloads the zip, checks its sha512, the bundle id, the version and
# (when the installed app is signed) the signing team, and leaves the helper
# that moves the new app in once the app has quit. The new app must then be
# <to>, validly signed, and pass --self-test. The app keeps its data in a
# temporary HOME and is not reopened after the swap.
set -eu
dir=$1 from=$2 feed=$3 to=$4
t=$(mktemp -d "${TMPDIR:-/tmp}/alma-update-e2e.XXXXXX")
trap 'rm -rf "${t:?}"' EXIT
mkdir -p "$t/install" "$t/home"
ditto -x -k "$dir/alma-$from-mac-arm64.zip" "$t/install"
app="$t/install/Alma.app"
version() { plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist" 2>/dev/null || true; }
fail() { echo "FAIL: $*"; exit 1; }

[ "$(version)" = "$from" ] || fail "the zip holds $(version), not $from"
codesign -dv "$app" 2>&1 | grep -E '^(Authority|TeamIdentifier)=' || true
echo "== $from updates from: $(sed -n 's/^url: //p' "$app/Contents/Resources/app-update.yml")"
echo "== $from: --self-test --update $feed"
HOME="$t/home" "$app/Contents/MacOS/Alma" --self-test --update "$feed" | tee "$t/update.json"
grep -q '"ok": true' "$t/update.json" || fail "the update did not stage"

i=0
while [ "$(version)" != "$to" ]; do
  i=$((i + 1))
  [ $i -lt 300 ] || { ls -la "$t/install"; fail "$to was not swapped in after 60s"; }
  sleep 0.2
done
echo "== swapped in: $(version)"
codesign --verify --deep --strict --verbose=1 "$app"
sleep 1
left=$(ls -A "$t/install")
[ "$left" = "Alma.app" ] || fail "left beside the app: $left"

echo "== $to: --self-test"
HOME="$t/home" "$app/Contents/MacOS/Alma" --self-test | tee "$t/report.json"
grep -q '"ok": true' "$t/report.json" || fail "$to does not pass --self-test"
grep -q "\"version\": \"$to\"" "$t/report.json" || fail "$to reports another version"
if grep -q '"versionMismatch": true' "$t/report.json"; then fail "the server's parts disagree on the version"; fi
echo "PASS: $from -> $to"
