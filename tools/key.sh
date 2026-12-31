#!/bin/sh
# Writes the signing key from a secret to a file: KEY_PEM=... sh tools/key.sh FOLDER creates FOLDER/key.pem
#
# $KEY_PEM is the PEM file as text or base64, with or without line breaks. It must match tools/cert.der, otherwise an
# update does not install over the existing app.
#
# Developed by Sultan Al Isaiee @foxoman -- www.foxoman.net
set -e
say() { echo "::error::$1"; [ -z "$GITHUB_STEP_SUMMARY" ] || printf '### No release: the signing key\n\n%s\n\nHow: docs/BUILDING.md\n' "$1" >> "$GITHUB_STEP_SUMMARY"; exit 1; }
[ -n "$(printf %s "$KEY_PEM" | tr -d ' \t\r\n')" ] || say "The secret ANDROID_KEY_PEM is empty, or is not there."
umask 077
mkdir -p "$1"
case "$KEY_PEM" in
  *"-----BEGIN "*) printf '%s\n' "$KEY_PEM" | tr -d '\r' > "$1/key.pem" ;;
  *) printf %s "$KEY_PEM" | tr -d ' \t\r\n' | base64 -d > "$1/key.pem" 2>/dev/null || say "The secret ANDROID_KEY_PEM is not the text of a key." ;;
esac
of=$(openssl pkey -in "$1/key.pem" -pubout 2>/dev/null) || say "The secret ANDROID_KEY_PEM is not a key."
[ "$of" = "$(openssl x509 -inform DER -in "$(dirname "$0")/cert.der" -noout -pubkey)" ] || say "The secret ANDROID_KEY_PEM is another key than the one Qaws is signed with."
echo "the key matches tools/cert.der"
