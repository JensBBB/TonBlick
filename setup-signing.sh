#!/bin/bash
# Legt einmalig das Codesignatur-Zertifikat „TonBlick Signing“ an (selbstsigniert, nur für diesen Mac).
# Damit signiert build.sh die App, und macOS behält Freigaben (vor allem die Systemaudio-Freigabe für den Pegel) auch nach Updates.
# Es werden keine Vertrauenseinstellungen geändert.
#   ./setup-signing.sh                 in den Anmelde-Schlüsselbund
#   ./setup-signing.sh <keychain>      in einen anderen Schlüsselbund (zum Testen)
set -euo pipefail
NAME="TonBlick Signing"
KEYCHAIN="${1:-$HOME/Library/Keychains/login.keychain-db}"

if security find-identity -p codesigning "$KEYCHAIN" 2>/dev/null | grep -q "\"$NAME\""; then
  echo "Das Zertifikat „${NAME}“ ist schon vorhanden."
  exit 0
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cat > "$TMP/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
CNF
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/cert.cnf" \
  -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
PASS=$(openssl rand -hex 16)
openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$NAME" \
  -out "$TMP/id.p12" -passout "pass:$PASS" 2>/dev/null \
  || openssl pkcs12 -export -legacy -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -name "$NAME" \
       -out "$TMP/id.p12" -passout "pass:$PASS"
# -T: codesign darf den Schlüssel ohne Rückfrage benutzen
security import "$TMP/id.p12" -k "$KEYCHAIN" -P "$PASS" -T /usr/bin/codesign >/dev/null
echo "Zertifikat „${NAME}“ angelegt (gültig 10 Jahre)."
