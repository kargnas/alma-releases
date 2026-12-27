# AGENTS.md

This repo builds kargnas/alma (a fork of yetone/alma) and publishes it on its Releases. The fork's app updates from these releases alone. README.md describes the workflows, the version scheme and the secrets.

## Rules

- A release goes out whole or not at all. Never publish before both builds pass and every file is on the draft at its size.
- Never publish a macOS app that is not signed with the Developer ID and notarized. An installed app refuses an update signed by another team, and each signature change asks the user for keychain and privacy permissions again.
- Release numbers must only go up under Alma's `Compare` (kargnas/alma `desktop-native/internal/nupdate/feed.go`). Do not add a `-suffix`: Compare reads it as a prerelease and sorts it below the plain version.
- The app must update from `https://github.com/kargnas/alma-releases/releases/latest/download/` and nowhere else. `build.yml` checks it.
- This repo is public. Never put device names, local paths, email addresses, what the user said, or secret values in commits, notes or logs.
- Never move secrets out of another repository.

## Checks

- After changing `scripts/version.sh` or `scripts/notes.sh`, run `scripts/version-test.sh`.
- After changing `scripts/certificate.sh`, run `scripts/certificate-test.sh` with OpenSSL 3 on PATH.
- After changing a workflow or a script, run `actionlint` and `shellcheck scripts/*.sh`.
