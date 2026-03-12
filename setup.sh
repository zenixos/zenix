#!/bin/bash
# Zenix Quick Installer
# One-command entry point for new users

echo "Starting Zenix setup..."

# Check dependencies
if ! command -v nu &> /dev/null; then
    echo "Nushell (nu) is not installed. Please install it first:"
    echo "  brew install nushell  # macOS"
    echo "  cargo install nu      # Other systems"
    exit 1
fi

if ! command -v jj &> /dev/null; then
    echo "Jujutsu (jj) is not installed. Recommended for version control:"
    echo "  brew install jj       # macOS"
    echo "  cargo install jj-cli  # Other systems"
    # We'll continue anyway, but it's good to warn the user
fi

# Run the Nushell setup script
nu system/lib/setup.nu "$@"

echo "Zenix setup finished!"
