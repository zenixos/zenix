#!/bin/bash
set -e

# Zenix Autonomous Installation Script
# This handles system dependencies, shell configuration, and Nushell interop.

echo "--- Zenix Installer ---"

# 1. Install Homebrew if missing
if ! command -v brew &> /dev/null; then
    echo "Homebrew not found. Installing..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi

# 2. Install dependencies via Brewfile (Preferred)
if command -v brew &> /dev/null; then
    echo "Installing system dependencies via Brewfile..."
    brew bundle --file=Brewfile
else
    echo "Homebrew not found and not installed. Attempting direct binary downloads..."
    # Fallback for Nushell (Apple Silicon example)
    if [[ "$(uname -m)" == "arm64" ]]; then
        curl -L https://github.com/nushell/nushell/releases/latest/download/nu-0.91.0-aarch64-apple-darwin.tar.gz | tar -xz
        mv nu-*-apple-darwin/nu ~/.local/bin/
    fi
    # Add other fallbacks as needed...
fi


# 3. Create symlinks (Standardized for Zenix)
# We handle these here in Bash for initial environment setup
ROOT_DIR=$(pwd)
mkdir -p "$HOME/zenix"
ln -sf "$ROOT_DIR" "$HOME/zenix"
ln -sf "$ROOT_DIR/system/lib" "$HOME/zenix_lib"

echo "Symlinks created: ~/zenix and ~/zenix_lib"

# 4. Configure Zsh (appending to ~/.zshrc.local)
ZSH_LOCAL="$HOME/.zshrc.local"
ZSH_SHIM="source ~/zenix_lib/env.sh"

if [ ! -f "$ZSH_LOCAL" ] || ! grep -q "$ZSH_SHIM" "$ZSH_LOCAL"; then
    echo -e "\n# Zenix project shim\n$ZSH_SHIM" >> "$ZSH_LOCAL"
    echo "Zsh configuration updated: $ZSH_LOCAL"
fi

# 5. Run Nushell setup for Nu-specific configuration
if command -v nu &> /dev/null; then
    echo "Running Nushell initializer..."
    nu system/lib/setup.nu
else
    echo "ERROR: Nushell was not installed correctly. Please check 'brew bundle' output."
    exit 1
fi

echo "--- Zenix Setup Finished! ---"
echo "Please restart your shell or run: source ~/.zshrc"
