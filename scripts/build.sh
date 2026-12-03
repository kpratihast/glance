#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
configuration="${1:-release}"
if [[ "$configuration" != release && "$configuration" != debug ]]; then
    print -u2 "Usage: scripts/build.sh [release|debug]"
    exit 1
fi
export CLANG_MODULE_CACHE_PATH="$PWD/.build/ModuleCache"
build_flags=()
if [[ "$configuration" == release ]]; then
    # Keep the local release bundle independent of dsymutil's external cache writes.
    build_flags=(-debug-info-format none)
fi
swift build --disable-sandbox --product Glance --configuration "$configuration" "${build_flags[@]}" --cache-path .build/cache --config-path .build/config --security-path .build/security
bundle="$PWD/build/Glance.app"
signing_dir="$PWD/.local-signing"
keychain="$signing_dir/Glance.keychain-db"
if [[ ! -f "$keychain" || ! -f "$signing_dir/password" || ! -f "$signing_dir/certificate.pem" ]]; then
    print -u2 "Run scripts/setup-local-signing.sh once. Builds require a persistent signing identity to preserve permissions."
    exit 1
fi
mkdir -p "$PWD/build"
staging="$(mktemp -d "$PWD/build/.stage.XXXXXX")"
trap 'rm -rf "$staging"' EXIT
staged_bundle="$staging/Glance.app"
mkdir -p "$staged_bundle/Contents/MacOS" "$staged_bundle/Contents/Resources"
cp ".build/$configuration/Glance" "$staged_bundle/Contents/MacOS/Glance"
cp Resources/Info.plist "$staged_bundle/Contents/Info.plist"
previous_build=0
if [[ -f "$bundle/Contents/Info.plist" ]]; then
    previous_build="$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$bundle/Contents/Info.plist" 2>/dev/null || print 0)"
fi
if [[ "$previous_build" != <-> ]]; then previous_build=0; fi
/usr/libexec/PlistBuddy -c "Set CFBundleVersion $((previous_build + 1))" "$staged_bundle/Contents/Info.plist"
signing_password="$(< "$signing_dir/password")"
/usr/bin/security unlock-keychain -p "$signing_password" "$keychain"
identity="$(/usr/bin/openssl x509 -in "$signing_dir/certificate.pem" -noout -fingerprint -sha1 | cut -d= -f2 | tr -d ':')"
/usr/bin/codesign --force --sign "$identity" --keychain "$keychain" --timestamp=none --identifier dev.glance.prototype "$staged_bundle"
/usr/bin/codesign --verify --strict "$staged_bundle"
/usr/bin/codesign -d -r- "$staged_bundle" > "$staging/signature.txt" 2>&1
sed -n '/designated =>/p' "$staging/signature.txt" > "$staging/requirement.txt"
if [[ ! -s "$staging/requirement.txt" ]] || /usr/bin/grep -q 'cdhash' "$staging/requirement.txt"; then
    print -u2 "Refusing a build without a stable code-signing requirement."
    exit 1
fi
if [[ -f "$signing_dir/designated-requirement.txt" ]]; then
    cmp -s "$signing_dir/designated-requirement.txt" "$staging/requirement.txt" || {
        print -u2 "Signing identity changed. Existing app and permissions were preserved; repair the signing setup."
        exit 1
    }
else
    cp "$staging/requirement.txt" "$signing_dir/designated-requirement.txt"
fi
# Replacing a running executable invalidates its in-memory signature and TCC checks.
if /usr/bin/pgrep -f "^${bundle}/Contents/MacOS/Glance([[:space:]]|$)" >/dev/null; then
    print -u2 "Glance is running. Quit Glance and rerun this build; the installed app was left intact."
    exit 1
fi
previous="$staging/previous.app"
if [[ -d "$bundle" ]]; then mv "$bundle" "$previous"; fi
if ! mv "$staged_bundle" "$bundle"; then
    if [[ -d "$previous" ]]; then mv "$previous" "$bundle"; fi
    exit 1
fi
print "Built $bundle with persistent local signing."
