#!/usr/bin/env bash
# Bootstrap the Linux desktop build. Only system packages require root.
set -euo pipefail
cd "$(dirname "$0")/../desktop"

if [[ ! -f /etc/os-release ]] || ! grep -q '^ID=ubuntu$' /etc/os-release; then
  echo "Run this script on Ubuntu 24.04 or later." >&2
  exit 1
fi
packages=(
  git ca-certificates curl wget file xz-utils build-essential pkg-config
  libssl-dev libgtk-3-dev libwebkit2gtk-4.1-dev libxdo-dev
  libayatana-appindicator3-dev librsvg2-dev libdbus-1-dev xdg-utils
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
  "${elevate[@]}" apt-get install -y --no-install-recommends "${missing[@]}"
fi

pkg-config --exists --print-errors gtk+-3.0 webkit2gtk-4.1 ayatana-appindicator3-0.1 dbus-1
if [[ ${1:-} == --system-only ]]; then exit 0; fi

# Keep the fallback toolchains local to this user and this invocation.
tools_dir="${XDG_DATA_HOME:-$HOME/.local/share}/glance/build-tools"
export PATH="$tools_dir/node/bin:$HOME/.cargo/bin:$PATH"
if ! node -e 'const [major, minor] = process.versions.node.split(".").map(Number); process.exit(major > 22 || (major === 22 && minor >= 12) ? 0 : 1)' 2>/dev/null || ! npm --version >/dev/null 2>&1; then
  case "$(uname -m)" in
    x86_64) arch=x64 ;;
    aarch64) arch=arm64 ;;
    *) echo "Install Node.js 22.12+ for this CPU." >&2; exit 1 ;;
  esac
  mkdir -p "$tools_dir"
  scratch=$(mktemp -d "$tools_dir/node.XXXXXX")
  trap 'rm -rf "$scratch"' EXIT
  (
    cd "$scratch"
    base=https://nodejs.org/dist/latest-v24.x
    curl -fsSL --retry 3 "$base/SHASUMS256.txt" -o checksums
    archive=$(awk -v suffix="-linux-$arch.tar.xz" 'index($2, suffix) { print $2; exit }' checksums)
    [[ "$archive" =~ ^node-v24\.[0-9]+\.[0-9]+-linux-(arm64|x64)\.tar\.xz$ ]]
    curl -fsSL --retry 3 "$base/$archive" -o "$archive"
    awk -v f="$archive" '$2 == f' checksums | sha256sum --check
    mkdir -p "$tools_dir/node"
    tar -xJf "$archive" -C "$tools_dir/node" --strip-components=1
  )
fi

rust_ready() {
  command -v cargo >/dev/null && rustc --version | awk -F '[ .]' '{exit !($2 > 1 || ($2 == 1 && $3 >= 93))}'
}
if ! rust_ready; then
  if ! command -v rustup >/dev/null; then
    curl --proto '=https' --tlsv1.2 -fsSL --retry 3 https://sh.rustup.rs | sh -s -- -y --profile minimal --no-modify-path --default-toolchain none
  fi
  rustup toolchain install stable --profile minimal
  export RUSTUP_TOOLCHAIN=stable
  rust_ready
fi
node --version
rustc --version
npm ci --include=dev
cargo fetch --locked --manifest-path src-tauri/Cargo.toml --target "$(rustc -vV | awk '/^host:/ {print $2}')"
case "${1:-}" in
  --dev) exec npm run tauri -- dev ;;
  --build) exec npm run tauri -- build --bundles deb -- --locked ;;
  "") echo "Dependencies are ready. Run ./scripts/setup-ubuntu.sh --dev to launch." ;;
  *) echo "Usage: $0 [--dev|--build|--system-only]" >&2; exit 2 ;;
esac
