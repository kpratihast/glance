#!/usr/bin/env bash
# Bootstrap the Linux desktop build. Only system packages require root.
set -euo pipefail
cd "$(dirname "$0")/../desktop"
case "${1:-}" in
  ""|--system-only|--dev|--build) ;;
  *) echo "Usage: $0 [--dev|--build|--system-only]" >&2; exit 2 ;;
esac

if [[ ! -f /etc/os-release ]] || ! grep -q '^ID=ubuntu$' /etc/os-release; then
  echo "Run this script on Ubuntu 24.04 or later." >&2
  exit 1
fi
packages=(
  git ca-certificates curl wget file xz-utils build-essential pkg-config
  libssl-dev libgtk-3-dev libwebkit2gtk-4.1-dev libxdo-dev
  libayatana-appindicator3-dev librsvg2-dev libdbus-1-dev xdg-utils gnome-keyring
)
missing=()
for package in "${packages[@]}"; do
  if [[ $(dpkg-query -W -f='${db:Status-Status}' "$package" 2>/dev/null || true) != installed ]]; then
    missing+=("$package")
  fi
done
if (( ${#missing[@]} )); then
  elevate=()
  if (( EUID != 0 )); then elevate=(sudo); fi
  "${elevate[@]}" apt-get update
  "${elevate[@]}" apt-get -o DPkg::Lock::Timeout=180 install -y --no-install-recommends "${missing[@]}"
fi

pkg-config --exists --print-errors gtk+-3.0 webkit2gtk-4.1 ayatana-appindicator3-0.1 dbus-1
if [[ ${1:-} == --system-only ]]; then exit 0; fi

source ../scripts/setup-toolchains.sh
npm ci --include=dev
cargo fetch --locked --manifest-path src-tauri/Cargo.toml --target "$(rustc -vV | awk '/^host:/ {print $2}')"
case "${1:-}" in
  --dev) exec npm run tauri -- dev ;;
  --build) exec npm run tauri -- build --bundles deb -- --locked ;;
  "") echo "Dependencies are ready. Run ./scripts/setup-ubuntu.sh --dev to launch." ;;
esac
