#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-debug}"

ARCH="$(uname -m)"
case "$ARCH" in
  aarch64|arm64) GODOT_ARCH="arm64" ;;
  x86_64|amd64) GODOT_ARCH="x86_64" ;;
  *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;;
esac

OS="$(uname -s)"
case "$OS" in
  Linux)
    GODOT_OS="linux"
    EXT="so"
    ;;
  Darwin)
    GODOT_OS="macos"
    EXT="dylib"
    ;;
  *)
    echo "Unsupported OS: $OS" >&2
    exit 1
    ;;
esac

export PATH="$HOME/.cargo/bin:$PATH"
cd "$ROOT_DIR/rust"

if [[ "$MODE" == "release" ]]; then
  cargo build --release -p remake-gdext
  SRC="$ROOT_DIR/rust/target/release/libremake_gdext.$EXT"
else
  cargo build -p remake-gdext
  SRC="$ROOT_DIR/rust/target/debug/libremake_gdext.$EXT"
fi

mkdir -p "$ROOT_DIR/game/bin"
DST="$ROOT_DIR/game/bin/libremake_gdext.${GODOT_OS}.${MODE}.${GODOT_ARCH}.${EXT}"
# Preserve the inode mapped by any running Godot process.
STAGED="$(mktemp "$DST.XXXXXXXX")"
trap 'rm -f "$STAGED"' EXIT
cp -p "$SRC" "$STAGED"
mv -f "$STAGED" "$DST"
echo "Installed GDExtension library: $DST"

# Load the extension at startup. Discovering it mid-import on a fresh
# Godot 4.8 project can abort the editor during shutdown.
EXTENSIONS="$ROOT_DIR/game/.godot/extension_list.cfg"
if [[ ! -e "$EXTENSIONS" ]]; then
  mkdir -p "$(dirname "$EXTENSIONS")"
  printf '%s\n' 'res://remake.gdextension' > "$EXTENSIONS"
fi
