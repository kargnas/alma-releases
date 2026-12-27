#!/usr/bin/env bash
# Checks scripts/certificate.sh with throwaway self-signed certificates.
# Needs OpenSSL 3 on PATH; nothing reaches the network.
#
#   scripts/certificate-test.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T=$(mktemp -d)
trap 'rm -rf "${T:?}"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }
export TEAM=TESTTEAM01

# p12 <common name> <team> <days>: a .p12 as Keychain Access writes it, in base64
p12() {
  openssl req -x509 -newkey rsa:2048 -nodes -keyout "$T/key" -out "$T/crt" -days "$3" \
    -subj "/CN=$1/OU=$2/O=Test" 2>/dev/null
  openssl pkcs12 -export -legacy -inkey "$T/key" -in "$T/crt" -passout pass:right | base64
}
check() { CERTIFICATE_P12=$1 CERTIFICATE_PASSWORD=$2 bash "$ROOT/scripts/certificate.sh" "$3" 2>&1; }

app="Developer ID Application: Test ($TEAM)"
good=$(p12 "$app" $TEAM 20)
check "$good" right 0 | grep -q "is good until" || fail "20 days left, 0 asked"
check "$good" right 10 | grep -q "is good until" || fail "20 days left, 10 asked"
if out=$(check "$good" right 30); then fail "20 days left passed for 30"; fi
grep -q "ends on" <<<"$out" || fail "said: $out"
if out=$(check "$good" wrong 0); then fail "opened with a wrong password"; fi
grep -q "does not open" <<<"$out" || fail "said: $out"
if out=$(check "" right 0); then fail "passed with no certificate"; fi
grep -q "is not set" <<<"$out" || fail "said: $out"
if out=$(check "$(p12 "$app" OTHERTEAM1 20)" right 0); then fail "passed with another team"; fi
grep -q "another team" <<<"$out" || fail "said: $out"
if out=$(check "$(p12 "Apple Development: Test" $TEAM 20)" right 0); then fail "passed with a development certificate"; fi
grep -q "no Developer ID Application" <<<"$out" || fail "said: $out"

echo "certificate-test: ok"
