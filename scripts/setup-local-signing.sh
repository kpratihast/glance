#!/bin/zsh
# A persistent, project-local code-signing identity. Does not change system trust.
set -euo pipefail
cd "${0:A:h:h}"
umask 077
signing_dir="$PWD/.local-signing"
keychain="$signing_dir/Glance.keychain-db"
mkdir -p "$signing_dir"
chmod 700 "$signing_dir"
if [[ -f "$keychain" && -f "$signing_dir/certificate.pem" && -f "$signing_dir/password" ]]; then
    print "Local signing identity already exists."
    exit 0
fi
if [[ -f "$keychain" ]]; then
    print -u2 "Incomplete local signing setup. Preserve .local-signing and repair it; do not rotate the identity."
    exit 1
fi
/usr/bin/openssl rand -base64 32 > "$signing_dir/password"
cat > "$signing_dir/certificate.cnf" <<'CONFIG'
[req]
distinguished_name = subject
x509_extensions = codesign
prompt = no
[subject]
CN = Glance Local Development
O = Glance Local Development
[codesign]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CONFIG
/usr/bin/openssl req -new -newkey rsa:2048 -x509 -sha256 -days 3650 -nodes \
    -config "$signing_dir/certificate.cnf" -keyout "$signing_dir/private.pem" \
    -out "$signing_dir/certificate.pem" 2> "$signing_dir/setup.log"
/usr/bin/openssl pkcs12 -export -name "Glance Local Development" \
    -inkey "$signing_dir/private.pem" -in "$signing_dir/certificate.pem" \
    -out "$signing_dir/identity.p12" -passout "file:$signing_dir/password"
signing_password="$(< "$signing_dir/password")"
/usr/bin/security create-keychain -p "$signing_password" "$keychain"
/usr/bin/security unlock-keychain -p "$signing_password" "$keychain"
/usr/bin/security import "$signing_dir/identity.p12" -k "$keychain" -P "$signing_password" -T /usr/bin/codesign > "$signing_dir/import.log" 2>&1
/usr/bin/security set-key-partition-list -S apple-tool: -s -k "$signing_password" "$keychain" > "$signing_dir/access.log" 2>&1
rm "$signing_dir/private.pem" "$signing_dir/identity.p12"
print "Created persistent local signing identity. No system trust settings changed."
