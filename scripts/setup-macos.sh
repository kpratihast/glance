#!/bin/bash
# Prepare a locally signed macOS app using the existing project identity.
set -euo pipefail
cd "$(dirname "$0")/.."

if [[ $(uname -s) != Darwin ]]; then
  echo "Run this script on macOS 14 or later." >&2
  exit 1
fi
if ! xcrun --find clang >/dev/null 2>&1; then
  xcode-select --install
  echo "Complete the Command Line Tools installation, then run this command again."
  exit 1
fi

source ./scripts/setup-toolchains.sh
npm --prefix desktop ci --include=dev
./scripts/setup-local-signing.sh
./scripts/build-desktop-macos.sh
open "build/Glance Desktop.app"
