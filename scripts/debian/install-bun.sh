#!/usr/bin/env bash
set -e

# Unattended Bun system installation script for Debian-based systems
# Great for CI/CD pipelines or Dockerfiles

# Exit if Bun is already installed
if command -v bun >/dev/null 2>&1; then
    echo "Bun is already installed."
    exit 0
fi

# Ensure root privileges
if [ "$EUID" -ne 0 ]; then
    if ! command -v sudo >/dev/null 2>&1; then
        echo "Run this script as root or install sudo."
        exit 1
    fi
    
    if ! sudo -v; then
        echo "You must have root privileges to run this script."
        exit 2
    fi
    
    SUDO="sudo -E"
else
    SUDO=""
fi

# Install required packages if missing
command -v curl >/dev/null 2>&1 || install_curl=1 
command -v unzip >/dev/null 2>&1 || install_unzip=1 

if [ -n "$install_curl" ] || [ -n "$install_unzip" ]; then
    # Check cache age
    cache_file="/var/cache/apt/pkgcache.bin"
    [ -f "$cache_file" ]; cache_status=$?
    cache_old=$(( $(date +%s) - $(stat -c "%Y" "$cache_file" 2>/dev/null || echo 0) ))

    # If cache doesn't exist or is older than 1 day, refresh cache
    if [ $cache_status -ne 0 ] || [ "$cache_old" -gt 86400 ]; then
        echo "Updating APT cache..."
        $SUDO apt-get update
    fi

    if [ -n "$install_curl" ]; then
        $SUDO apt-get install -y curl
    fi

    if [ -n "$install_unzip" ]; then
        $SUDO apt-get install -y unzip
    fi

    # Re-clear cache after updating if it didn't exist
    if [ $cache_status -ne 0 ]; then
        echo "Clearing APT cache..."
        $SUDO apt-get clean
    fi
fi

# Install Bun
export BUN_INSTALL="/opt/bun"
if ! curl -fsSL https://bun.sh/install | $SUDO bash; then
    echo "Bun installation failed."
    exit 3
fi

# Create symlinks to bun binaries
bin_paths=/opt/bun/bin/*
for bin in $bin_paths; do
    base_bin=$(basename "$bin")
    $SUDO ln -sf "$BUN_INSTALL/bin/$base_bin" "/usr/local/bin/$base_bin"
done

bin_names=$(echo $bin_paths | xargs -n1 basename | tr '\n' ' ')
echo "Created symlinks for: $bin_names"
