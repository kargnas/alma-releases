#!/usr/bin/env bash
# The numbers of the releases here. A release is tagged v<base>.<n>: <base>
# is kargnas/alma's package.json version (the yetone/alma release the fork
# is built on, x.y.z) and <n> counts the releases on that base. Alma compares
# versions number by number (desktop-native/internal/nupdate Compare), so
# v0.4.3098.2 is above v0.4.3098.1 and above a local 0.4.3098 build, and
# v0.4.3140.1 is above v0.4.3098.9.
#
#   scripts/version.sh newest REPO      the highest published release
#   scripts/version.sh next REPO BASE   the version of the next release on
#                                       BASE, which must come out above
#                                       every release tag of REPO
#   scripts/version.sh source REPO      the kargnas/alma commit the highest
#                                       published release was built from
#                                       (its notes link it), or nothing
#                                       when there is no release
#
# newest and source read the published releases, drafts and prereleases
# left out. next counts the repo's tags instead: a published release that
# was deleted keeps its tag, so its number is never handed to other builds,
# which apps that installed it would never take. A draft (a test run) makes
# no tag. A failed read fails the script: never a guess.
set -euo pipefail

TAG='^v[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'

# the release tags among those on stdin, lowest first
ordered() {
  { grep -E "$TAG" || true; } |
    sed -E 's/^v([0-9]+)\.([0-9]+)\.([0-9]+)\.([0-9]+)$/\1 \2 \3 \4 &/' |
    sort -k1,1n -k2,2n -k3,3n -k4,4n | cut -d' ' -f5
}

# gh lists the newest 100 by date; releases only ever go up, so the highest
# is among them
published() {
  gh release list -R "$1" -L 100 --exclude-drafts --exclude-pre-releases --json tagName -q '.[].tagName'
}

tags() {
  gh api --paginate "repos/$1/git/matching-refs/tags/v" -q '.[].ref | ltrimstr("refs/tags/")'
}

# set -e does not reach a function run in $(...), so a failure is returned
newest() {
  local list
  list=$(published "$1") || return 1
  printf '%s\n' "$list" | ordered | tail -1
}

case "${1:-}" in
newest)
  newest "$2"
  ;;
next)
  base=$3
  [[ "$base" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "version.sh: $base is not an x.y.z version" >&2; exit 2; }
  list=$(tags "$2")
  last=$(printf '%s\n' "$list" | ordered | awk -v p="v$base." 'index($0, p) == 1' | tail -1)
  version="$base.$(( ${last##*.} + 1 ))"
  top=$(printf '%s\n' "$list" | ordered | tail -1)
  if [ -n "$top" ] && [ "$(printf '%s\nv%s\n' "$top" "$version" | ordered | tail -1)" != "v$version" ]; then
    echo "version.sh: v$version would not be above $top, the highest release tag (did package.json's version go down?)" >&2
    exit 1
  fi
  echo "$version"
  ;;
source)
  top=$(newest "$2")
  [ -n "$top" ] || exit 0
  body=$(gh release view "$top" -R "$2" --json body -q .body)
  sha=$(printf '%s\n' "$body" | { grep -oE 'github\.com/kargnas/alma/commit/[0-9a-f]{40}' || true; } | head -1)
  [ -n "$sha" ] || { echo "version.sh: the notes of $top link no kargnas/alma commit" >&2; exit 1; }
  echo "${sha##*/}"
  ;;
*)
  echo "usage: $0 newest|next|source REPO [BASE]" >&2
  exit 2
  ;;
esac
