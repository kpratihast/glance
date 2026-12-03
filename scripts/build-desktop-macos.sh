#!/bin/zsh
# Install the Tauri preview at a stable path with the project's local signing identity.
set -euo pipefail
cd "${0:A:h:h}"
root="$PWD"
bundle="$root/build/Glance Desktop.app"
signing="$root/.local-signing"
keychain="$signing/Glance.keychain-db"
if [[ ! -f "$keychain" || ! -f "$signing/password" || ! -f "$signing/certificate.pem" ]]; then
    print -u2 "Set up the project identity with scripts/setup-local-signing.sh, then rerun."
    exit 1
fi
cd desktop
npm run tauri -- build --bundles app
mkdir -p "$root/build"
stage="$(mktemp -d "$root/build/.desktop-stage.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
staged="$stage/Glance Desktop.app"
ditto "src-tauri/target/release/bundle/macos/Glance Desktop.app" "$staged"
identity="$(openssl x509 -in "$signing/certificate.pem" -noout -fingerprint -sha1 | cut -d= -f2 | tr -d ':')"
security unlock-keychain -p "$(< "$signing/password")" "$keychain"
codesign --force --keychain "$keychain" --sign "$identity" --timestamp=none "$staged"
codesign --verify --strict "$staged"
designated() { codesign -d -r- "$1" 2>&1 | sed -n '/^designated =>/p'; }
requirement="$(designated "$staged")"
if [[ -z "$requirement" || "$requirement" == *cdhash* ]]; then
    print -u2 "The preview needs a stable designated requirement."
    exit 1
fi
if [[ -d "$bundle" && "$(designated "$bundle")" != "$requirement" ]]; then
    print -u2 "The existing preview has a different signing identity."
    exit 1
fi
if pgrep -f "^$bundle/Contents/MacOS/glance-desktop([[:space:]]|$)" >/dev/null; then
    print -u2 "Quit Glance Desktop before replacing its running binary."
    exit 1
fi
if [[ -d "$bundle" ]]; then mv "$bundle" "$stage/previous.app"; fi
if ! mv "$staged" "$bundle"; then
    if [[ -d "$stage/previous.app" ]]; then mv "$stage/previous.app" "$bundle"; fi
    exit 1
fi
print "Built $bundle"
