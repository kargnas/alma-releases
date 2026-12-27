#!/usr/bin/env bash
# Checks the Developer ID certificate the macOS app is signed with:
#
#   CERTIFICATE_P12=<base64> CERTIFICATE_PASSWORD=<...> scripts/certificate.sh <days>
#
# It fails when the certificate ends within <days> days (0: has ended), is
# no Developer ID Application certificate, or belongs to another team than
# TEAM: an installed app refuses an update signed by another team. Only the
# end date is printed. Needs OpenSSL 3, for -legacy: Keychain Access writes
# .p12 files with ciphers OpenSSL 3 keeps there.
set -euo pipefail

DAYS=$1
# the team of every published release, which its signature shows to anyone
TEAM=${TEAM:-6YQH3QFFK8}

fail() { echo "::error::$*"; exit 1; }

[ -n "${CERTIFICATE_P12:-}" ] || fail "MAC_CERTIFICATE_P12 is not set"
export CERTIFICATE_PASSWORD
cert=$(printf '%s' "$CERTIFICATE_P12" | base64 --decode |
  openssl pkcs12 -legacy -nokeys -clcerts -passin env:CERTIFICATE_PASSWORD 2>/dev/null) ||
  fail "MAC_CERTIFICATE_P12 does not open with MAC_CERTIFICATE_PASSWORD"
subject=$(openssl x509 -noout -subject -nameopt multiline <<<"$cert")
grep -q 'commonName *= Developer ID Application: ' <<<"$subject" ||
  fail "MAC_CERTIFICATE_P12 holds no Developer ID Application certificate"
grep -q "organizationalUnitName *= $TEAM\$" <<<"$subject" ||
  fail "MAC_CERTIFICATE_P12 belongs to another team: installed apps would refuse its releases"

end=$(openssl x509 -noout -enddate <<<"$cert" | cut -d= -f2)
openssl x509 -noout -checkend $((DAYS * 86400)) <<<"$cert" > /dev/null ||
  fail "The Developer ID certificate ends on $end. No macOS release can be signed after that: replace it (README: 인증서 바꾸기)"
echo "The Developer ID certificate is good until $end"
