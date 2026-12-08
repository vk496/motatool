#!/bin/sh
# Install a prebuilt motatool (Linux / macOS, x86_64 / arm64) from the GitHub releases:
#
#   curl -fsSL https://raw.githubusercontent.com/vk496/motatool/main/install.sh | sh
#
# Environment:
#   MOTATOOL_VERSION      release tag to install, e.g. v0.1.0 (default: the latest release)
#   MOTATOOL_INSTALL_DIR  where to put the binary (default: ~/.local/bin)
#
# The archive's SHA-256 is checked against the .sha256 published next to it before anything is installed.
set -eu

repo=vk496/motatool
dir=${MOTATOOL_INSTALL_DIR:-$HOME/.local/bin}

err() { echo "motatool install: $*" >&2; exit 1; }

case "$(uname -s)" in
  Linux)  os=unknown-linux-musl ;;
  Darwin) os=apple-darwin ;;
  *) err "no prebuilt binary for $(uname -s); on Windows download the .zip from https://github.com/$repo/releases, elsewhere: cargo install --git https://github.com/$repo --locked" ;;
esac
case "$(uname -m)" in
  x86_64 | amd64)  arch=x86_64 ;;
  aarch64 | arm64) arch=aarch64 ;;
  *) err "no prebuilt binary for $(uname -m); build it: cargo install --git https://github.com/$repo --locked" ;;
esac
asset=motatool-$arch-$os.tar.gz

if [ -n "${MOTATOOL_BASE_URL:-}" ]; then          # testing hook: a mirror holding the same asset names
  base=$MOTATOOL_BASE_URL
elif [ -n "${MOTATOOL_VERSION:-}" ]; then
  base=https://github.com/$repo/releases/download/$MOTATOOL_VERSION
else
  base=https://github.com/$repo/releases/latest/download
fi

if command -v curl >/dev/null 2>&1; then
  fetch() { curl -fsSL -o "$2" "$1"; }
elif command -v wget >/dev/null 2>&1; then
  fetch() { wget -q -O "$2" "$1"; }
else
  err "need curl or wget"
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT INT TERM

echo "downloading $base/$asset"
fetch "$base/$asset" "$tmp/$asset" || err "download failed: $base/$asset"
fetch "$base/$asset.sha256" "$tmp/$asset.sha256" || err "download failed: $base/$asset.sha256"

if command -v sha256sum >/dev/null 2>&1; then
  (cd "$tmp" && sha256sum -c "$asset.sha256" >/dev/null) || err "checksum mismatch for $asset"
elif command -v shasum >/dev/null 2>&1; then
  (cd "$tmp" && shasum -a 256 -c "$asset.sha256" >/dev/null) || err "checksum mismatch for $asset"
else
  err "need sha256sum or shasum to verify the download"
fi

tar xzf "$tmp/$asset" -C "$tmp" motatool
mkdir -p "$dir"
mv -f "$tmp/motatool" "$dir/motatool"
chmod 755 "$dir/motatool"

echo "installed $("$dir/motatool" --version) to $dir/motatool"
case ":$PATH:" in
  *":$dir:"*) ;;
  *) echo "note: $dir is not on your PATH; add it, e.g.  export PATH=\"$dir:\$PATH\"" ;;
esac
