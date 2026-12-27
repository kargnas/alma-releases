#!/usr/bin/env bash
# Checks scripts/version.sh and scripts/notes.sh against a fake gh on PATH
# and a local git repository: nothing reaches the network.
#
#   scripts/version-test.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
V="$ROOT/scripts/version.sh"
N="$ROOT/scripts/notes.sh"
T=$(mktemp -d)
trap 'rm -rf "${T:?}"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

# the fake: lists the published releases from $T/tags (newest first, as gh
# does), the repo's git tags from $T/tags and $T/deleted (releases deleted
# after publishing, whose tags stay), answers a release's body from
# $T/body.<tag> and its release-notes.json from $T/json.<tag>
mkdir "$T/bin"
cat > "$T/bin/gh" <<'EOF'
#!/usr/bin/env bash
d="$(dirname "$0")/.."
case "$1 $2" in
  "release list") cat "$d/tags" ;;
  "api --paginate") cat "$d/tags" "$d/deleted" ;;
  "release view") [ -f "$d/body.$3" ] && cat "$d/body.$3" || { echo "release not found" >&2; exit 1; } ;;
  "release download")
    tag=$3
    [ -f "$d/json.$tag" ] || { echo "no asset" >&2; exit 1; }
    while [ $# -gt 1 ]; do [ "$1" = -O ] && { cp "$d/json.$tag" "$2" || exit 1; }; shift; done ;;
  *) echo "fake gh: $*" >&2; exit 1 ;;
esac
EOF
chmod +x "$T/bin/gh"
export PATH="$T/bin:$PATH"
R=kargnas/alma-releases
tags() { printf '%s\n' "$@" > "$T/tags"; }
: > "$T/deleted"

# no release yet
: > "$T/tags"
[ -z "$(bash "$V" newest $R)" ] || fail "newest with none"
[ "$(bash "$V" next $R 0.4.3098)" = 0.4.3098.1 ] || fail "the first release"
[ -z "$(bash "$V" source $R)" ] || fail "source with none"

# the count goes on on the same base and starts again on a higher one
tags v0.4.3098.2 v0.4.3098.1
[ "$(bash "$V" next $R 0.4.3098)" = 0.4.3098.3 ] || fail "next on the same base"
[ "$(bash "$V" next $R 0.4.3140)" = 0.4.3140.1 ] || fail "next on a higher base"

# a release deleted after publishing keeps its tag, and its number
tags v0.4.3140.1
echo v0.4.3140.2 > "$T/deleted"
[ "$(bash "$V" newest $R)" = v0.4.3140.1 ] || fail "newest is published only"
[ "$(bash "$V" next $R 0.4.3140)" = 0.4.3140.3 ] || fail "a deleted release's number came back"
: > "$T/deleted"

# numbers, not text
tags v0.4.3098.10 v0.4.3098.9 v0.4.999.20
[ "$(bash "$V" newest $R)" = v0.4.3098.10 ] || fail "10 over 9, 3098 over 999"
[ "$(bash "$V" next $R 0.4.3098)" = 0.4.3098.11 ] || fail "next after 10"

# a base below the highest release never gives a lower version
tags v0.4.3140.1 v0.4.3098.4
if bash "$V" next $R 0.4.3098 >/dev/null 2>&1; then fail "a base below the releases gave a version"; fi

# only v<x.y.z>.<n> tags count, and a base is matched whole
tags vnext v0.4.3099 v0.4.3098.1-rc v0.4.30981.7 v0.4.3098.5
[ "$(bash "$V" newest $R)" = v0.4.30981.7 ] || fail "stray tags"
if bash "$V" next $R 0.4.3098 >/dev/null 2>&1; then fail "0.4.3098.6 is not above 0.4.30981.7"; fi
tags v0.4.3098.5
[ "$(bash "$V" next $R 0.4.3098)" = 0.4.3098.6 ] || fail "next after 5"
if bash "$V" next $R 0.4 >/dev/null 2>&1; then fail "took a base that is not x.y.z"; fi

# source: the commit the newest release's notes link
sha=0123456789abcdef0123456789abcdef01234567
tags v0.4.3098.5 v0.4.3098.4
echo "built from [x](https://github.com/kargnas/alma/commit/$sha)" > "$T/body.v0.4.3098.5"
[ "$(bash "$V" source $R)" = "$sha" ] || fail "source"
echo "no link" > "$T/body.v0.4.3098.5"
if bash "$V" source $R >/dev/null 2>&1; then fail "source without a link"; fi

# notes: a source history main <- a <- b <- c, with a side branch merged
# into c (first-parent keeps the merge, not the side commit)
S="$T/src"
git init -q -b fork "$S"
git -C "$S" config user.name test
git -C "$S" config user.email test@example.com
git -C "$S" config uploadpack.allowFilter true
git -C "$S" config uploadpack.allowAnySHA1InWant true
c() { git -C "$S" commit -q --allow-empty -m "$1"; git -C "$S" rev-parse HEAD; }
a=$(c "feat: a")
c "fix: b" > /dev/null
git -C "$S" checkout -q -b side
c "side: hidden" > /dev/null
git -C "$S" checkout -q fork
git -C "$S" merge -q --no-ff -m "fix: c (#3)" side
cc=$(git -C "$S" rev-parse HEAD)
export SOURCE_GIT="file://$S"

: > "$T/tags"
bash "$N" 0.4.3098.1 "$a" $R "$T/n1" > /dev/null
grep -q "첫 릴리스" "$T/n1/changes.md" || fail "first notes"
[ "$(jq length "$T/n1/release-notes.json")" = 1 ] || fail "first release-notes.json"
grep -q "alma-0.4.3098.1-mac-arm64.dmg" "$T/n1/notes.md" || fail "install links"

# the release published with those notes: version.sh reads its commit back
tags v0.4.3098.1
cp "$T/n1/notes.md" "$T/body.v0.4.3098.1"
cp "$T/n1/release-notes.json" "$T/json.v0.4.3098.1"
[ "$(bash "$V" source $R)" = "$a" ] || fail "source of notes.md"

bash "$N" 0.4.3098.2 "$cc" $R "$T/n2" > /dev/null
[ "$(cat "$T/n2/changes.md")" = "$(printf -- '- fix: c (#3)\n- fix: b')" ] || fail "changes: $(cat "$T/n2/changes.md")"
[ "$(jq -r '[.[].tag_name] | join(" ")' "$T/n2/release-notes.json")" = "v0.4.3098.2 v0.4.3098.1" ] || fail "release-notes.json order"
grep -q "원본 Alma 0.4.3098 버전" "$T/n2/notes.md" || fail "base in the notes"

# the same commit again, and a commit gone from the source
tags v0.4.3098.2 v0.4.3098.1
cp "$T/n2/notes.md" "$T/body.v0.4.3098.2"
cp "$T/n2/release-notes.json" "$T/json.v0.4.3098.2"
bash "$N" 0.4.3098.3 "$cc" $R "$T/n3" > /dev/null
grep -q "같은 커밋" "$T/n3/changes.md" || fail "rebuild of the same commit"
sed -i.bak "s/$cc/ffffffffffffffffffffffffffffffffffffffff/" "$T/body.v0.4.3098.2"
bash "$N" 0.4.3098.3 "$cc" $R "$T/n4" > /dev/null
grep -q "커밋이 kargnas/alma에 없어서" "$T/n4/changes.md" || fail "a commit gone"

# the release before has no release-notes.json: fail, never drop the list
cp "$T/n2/notes.md" "$T/body.v0.4.3098.2"
rm "$T/json.v0.4.3098.2"
if bash "$N" 0.4.3098.3 "$cc" $R "$T/n5" > /dev/null 2>&1; then fail "notes without the list before"; fi

# gh failing fails every read: never a guess
printf '#!/usr/bin/env bash\necho "HTTP 502" >&2; exit 1\n' > "$T/bin/gh"
if bash "$V" newest $R >/dev/null 2>&1; then fail "a failed list gave a newest"; fi
if bash "$V" next $R 0.4.3098 >/dev/null 2>&1; then fail "a failed list gave a next"; fi
if bash "$V" source $R >/dev/null 2>&1; then fail "a failed list gave a source"; fi
if bash "$N" 0.4.3098.3 "$cc" $R "$T/n6" >/dev/null 2>&1; then fail "a failed list gave notes"; fi

echo "version-test: ok"
