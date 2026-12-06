# Sourced by the Ubuntu and macOS installers. Keep fallback tools in user storage.
tools_dir="${XDG_DATA_HOME:-$HOME/.local/share}/glance/build-tools"
export PATH="$tools_dir/node/bin:${CARGO_HOME:-$HOME/.cargo}/bin:$PATH"

node_ready() {
  node -e 'const [major, minor] = process.versions.node.split(".").map(Number); process.exit(major > 22 || (major === 22 && minor >= 12) ? 0 : 1)' 2>/dev/null &&
    npm --version >/dev/null 2>&1
}

install_node() (
  case "$(uname -m)" in
    x86_64) arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) echo "Install Node.js 22.12+ for this CPU." >&2; exit 1 ;;
  esac
  case "$(uname -s)" in
    Linux) platform=linux; checksum=(sha256sum) ;;
    Darwin) platform=darwin; checksum=(shasum -a 256) ;;
  esac
  mkdir -p "$tools_dir"
  scratch=$(mktemp -d "$tools_dir/node.XXXXXX")
  trap 'rm -rf "$scratch"' EXIT
  cd "$scratch"
  base=https://nodejs.org/dist/latest-v24.x
  curl -fsSL --retry 3 "$base/SHASUMS256.txt" -o checksums
  archive=$(awk -v suffix="-$platform-$arch.tar.gz" 'index($2, suffix) { print $2; exit }' checksums)
  [[ "$archive" =~ ^node-v24\.[0-9]+\.[0-9]+-(linux|darwin)-(arm64|x64)\.tar\.gz$ ]]
  curl -fsSL --retry 3 "$base/$archive" -o "$archive"
  awk -v f="$archive" '$2 == f' checksums | "${checksum[@]}" -c
  mkdir unpacked
  tar -xzf "$archive" -C unpacked --strip-components=1
  if [[ -d "$tools_dir/node" ]]; then mv "$tools_dir/node" "$scratch/old"; fi
  if ! mv unpacked "$tools_dir/node"; then
    if [[ -d old ]]; then mv old "$tools_dir/node"; fi
    exit 1
  fi
)

rust_ready() {
  command -v cargo >/dev/null && rustc --version | awk -F '[ .]' '{exit !($2 > 1 || ($2 == 1 && $3 >= 93))}'
}

if ! node_ready; then
  install_node
  hash -r
  node_ready
fi
if ! rust_ready; then
  if ! command -v rustup >/dev/null; then
    curl --proto '=https' --tlsv1.2 -fsSL --retry 3 https://sh.rustup.rs |
      sh -s -- -y --profile minimal --no-modify-path --default-toolchain none
    hash -r
  fi
  rustup toolchain install stable --profile minimal
  export RUSTUP_TOOLCHAIN=stable
  rust_ready
fi
node --version
rustc --version
