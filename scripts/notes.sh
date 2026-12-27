#!/usr/bin/env bash
# The notes of one release, from kargnas/alma's history:
#
#   scripts/notes.sh <version> <sha> <repo> <out>
#
# <version> is the release (0.4.3098.2), <sha> the kargnas/alma commit it is
# built from, <repo> the repo it is published in. It writes
#
#   <out>/notes.md            the release's body on GitHub: the commit it is
#                             built from (scripts/version.sh source reads that
#                             link), the changes, and how to install
#   <out>/changes.md          the changes alone: the commits on the first-parent
#                             line since the commit of the release before
#   <out>/release-notes.json  the update dialog's notes of the latest 30
#                             releases, which Alma reads beside the feed
#                             (desktop-native/internal/nupdate/notes.go):
#                             this one's on top of the list the release
#                             before carried
#
# GH_TOKEN reads the releases. A failed read fails the script.
set -euo pipefail

VERSION=$1
SHA=$2
REPO=$3
OUT=$4
# the tests point this at a local repository
SOURCE_GIT=${SOURCE_GIT:-https://github.com/kargnas/alma.git}
MAX_LINES=100

[[ "$VERSION" =~ ^([0-9]+\.[0-9]+\.[0-9]+)\.[0-9]+$ ]] || { echo "notes.sh: $VERSION is not an x.y.z.n version" >&2; exit 2; }
BASE=${BASH_REMATCH[1]}
[[ "$SHA" =~ ^[0-9a-f]{40}$ ]] || { echo "notes.sh: $SHA is not a commit" >&2; exit 2; }
HERE=$(dirname "$0")
PREV_TAG=$("$HERE/version.sh" newest "$REPO")
PREV_SHA=""
[ -z "$PREV_TAG" ] || PREV_SHA=$("$HERE/version.sh" source "$REPO")

T=$(mktemp -d)
trap 'rm -rf "${T:?}"' EXIT
mkdir -p "$OUT"

# Commits only, no trees or files: the log needs nothing else.
git -C "$T" init -q
git -C "$T" remote add origin "$SOURCE_GIT"
git -C "$T" config remote.origin.promisor true
git -C "$T" config extensions.partialClone origin
git -C "$T" fetch -q --filter=tree:0 origin "$SHA"
if [ -z "$PREV_SHA" ]; then
  echo "- 이 저장소의 첫 릴리스입니다." > "$T/changes"
elif git -C "$T" fetch -q --filter=tree:0 origin "$PREV_SHA" 2>/dev/null; then
  git -C "$T" log --first-parent --format='- %s' "$PREV_SHA..$SHA" > "$T/all"
  total=$(wc -l < "$T/all" | tr -d ' ')
  head -n "$MAX_LINES" "$T/all" > "$T/changes"
  if [ "$total" -gt "$MAX_LINES" ]; then
    echo "- 이 밖에 $((total - MAX_LINES))개 [커밋](https://github.com/kargnas/alma/compare/$PREV_SHA...$SHA)" >> "$T/changes"
  elif [ "$total" = 0 ]; then
    echo "- 이전 릴리스(${PREV_TAG})와 같은 커밋으로 다시 만든 빌드입니다." > "$T/changes"
  fi
else
  # The commit of the release before is gone from kargnas/alma (history
  # rewritten): the notes say so rather than list a wrong range.
  echo "::warning::kargnas/alma no longer has $PREV_SHA, the commit of $PREV_TAG"
  echo "- 이전 릴리스(${PREV_TAG})를 만든 커밋이 kargnas/alma에 없어서 바뀐 내용을 적지 못했습니다." > "$T/changes"
fi
cp "$T/changes" "$OUT/changes.md"

FILES="https://github.com/$REPO/releases/download/v$VERSION"
{
  echo "kargnas/alma의 [\`${SHA:0:9}\`](https://github.com/kargnas/alma/commit/$SHA)로 만든 빌드입니다. 원본 Alma ${BASE} 버전을 바탕으로 합니다."
  echo
  echo "## 바뀐 내용"
  echo
  cat "$T/changes"
  echo
  echo "## 설치"
  echo
  echo "설치한 앱은 이 저장소의 릴리스로 스스로 업데이트합니다. 처음 설치할 때만 아래 파일을 받으세요."
  echo
  echo "- **macOS (Apple Silicon):** [\`alma-$VERSION-mac-arm64.dmg\`]($FILES/alma-$VERSION-mac-arm64.dmg)"
  echo "- **Windows (x64):** [\`alma-$VERSION-win-x64.exe\`]($FILES/alma-$VERSION-win-x64.exe). 서명하지 않은 설치 파일이라 Windows가 실행을 막으면 \"추가 정보\"를 누른 뒤 \"실행\"을 누르세요."
} > "$OUT/notes.md"

if [ -n "$PREV_TAG" ]; then
  gh release download "$PREV_TAG" -R "$REPO" -p release-notes.json -O "$T/before.json"
else
  echo '[]' > "$T/before.json"
fi
jq --arg tag "v$VERSION" --rawfile body "$OUT/changes.md" \
  '([{tag_name: $tag, body: $body, draft: false, prerelease: false}] + [.[] | select(.tag_name != $tag)])[:30]' \
  "$T/before.json" > "$OUT/release-notes.json"
echo "notes of v$VERSION: $(wc -l < "$OUT/changes.md" | tr -d ' ') lines since ${PREV_TAG:-nothing}; release-notes.json lists $(jq length "$OUT/release-notes.json")"
