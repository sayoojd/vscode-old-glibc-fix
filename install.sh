#!/bin/bash
# Installation script for VS Code and Antigravity IDE custom GLIBC compatibility environment

set -e

echo "=== VS Code Server GLIBC Compatibility Installer ==="

# 1. Check prerequisites
for cmd in ar tar curl sed; do
  if ! command -v $cmd &> /dev/null; then
    echo "Error: Required command '$cmd' is not installed." >&2
    exit 1
  fi
done

# 2. Setup directories
echo "Creating directories..."
mkdir -p "$HOME/bin"
mkdir -p "$HOME/opt/glibc-2.31"
mkdir -p "$HOME/tmp/glibc-compat-install"

cd "$HOME/tmp/glibc-compat-install"

# 3. Download and extract GLIBC 2.31 (libc6 package from Ubuntu Focal)
LIBC_DEB="libc6_2.31-0ubuntu9.16_amd64.deb"
LIBC_URLS=(
  "http://archive.ubuntu.com/ubuntu/pool/main/g/glibc/${LIBC_DEB}"
  "http://mirrors.kernel.org/ubuntu/pool/main/g/glibc/${LIBC_DEB}"
  "http://security.ubuntu.com/ubuntu/pool/main/g/glibc/${LIBC_DEB}"
)

downloaded=false
for url in "${LIBC_URLS[@]}"; do
  echo "Downloading libc6 from: $url ..."
  if curl -sSL -f -o "$LIBC_DEB" "$url"; then
    downloaded=true
    break
  fi
done

if [ "$downloaded" = false ]; then
  echo "Error: Failed to download libc6 package." >&2
  exit 1
fi

echo "Extracting libc6..."
ar x "$LIBC_DEB" data.tar.xz
tar -xf data.tar.xz -C "$HOME/opt/glibc-2.31" ./lib/x86_64-linux-gnu

# 4. Copy mock-patchelf and spawn-patch.js
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
echo "Installing scripts into ~/bin..."
cp "${SCRIPT_DIR}/mock-patchelf" "$HOME/bin/mock-patchelf"
cp "${SCRIPT_DIR}/spawn-patch.js" "$HOME/bin/spawn-patch.js"
chmod +x "$HOME/bin/mock-patchelf"

# 5. Prepend configuration block to ~/.bashrc
if ! grep -q "VSCODE_SERVER_CUSTOM_GLIBC_LINKER" "$HOME/.bashrc"; then
  echo "Adding environment variables to the top of ~/.bashrc..."
  cat - "$HOME/.bashrc" << 'EOW' > "$HOME/.bashrc.new"
# Custom GLIBC 2.31 configuration for VS Code & Antigravity IDE
export VSCODE_SERVER_CUSTOM_GLIBC_LINKER=$HOME/opt/glibc-2.31/lib/x86_64-linux-gnu/ld-2.31.so
export VSCODE_SERVER_CUSTOM_GLIBC_PATH=$HOME/opt/glibc-2.31/lib/x86_64-linux-gnu:/usr/local/lib64
export VSCODE_SERVER_PATCHELF_PATH=$HOME/bin/mock-patchelf

export ANTIGRAVITY_IDE_SERVER_CUSTOM_GLIBC_LINKER=$HOME/opt/glibc-2.31/lib/x86_64-linux-gnu/ld-2.31.so
export ANTIGRAVITY_IDE_SERVER_CUSTOM_GLIBC_PATH=$HOME/opt/glibc-2.31/lib/x86_64-linux-gnu:/usr/local/lib64
export ANTIGRAVITY_IDE_SERVER_PATCHELF_PATH=$HOME/bin/mock-patchelf

EOW
  mv "$HOME/.bashrc.new" "$HOME/.bashrc"
else
  echo "GLIBC environment configuration already exists in ~/.bashrc."
fi

# 6. Touch requirement check bypass files
echo "Creating pre-flight skip bypass flags in /tmp..."
touch /tmp/vscode-skip-server-requirements-check
touch /tmp/antigravity-ide-skip-server-requirements-check

# 7. Cleanup temp files
echo "Cleaning up temporary files..."
cd "$HOME"
rm -rf "$HOME/tmp/glibc-compat-install"

echo "=== Installation Completed Successfully ==="
echo "Please restart your SSH connection or source ~/.bashrc."
