#!/usr/bin/env bash
#
# install-yay-arch.sh — Build and install yay (AUR helper) on Arch Linux / Arch Linux ARM.
#
# Pull and run on the target machine:
#   curl -fsSL https://raw.githubusercontent.com/<you>/<repo>/main/install-yay-arch.sh | bash
#
# What it does (non-interactive):
#   1. Refuses to run as root (makepkg must never run as root).
#   2. Confirms a pacman-based Arch system.
#   3. Installs build deps: base-devel, git, go.
#   4. Clones the yay PKGBUILD from the AUR (works on x86_64, armv7h, aarch64).
#   5. Builds with makepkg -si and installs the package via sudo pacman.
#   6. Verifies yay is installed and prints its version.
#
# Requirements: a normal user account with sudo access on Arch / Arch Linux ARM.

set -euo pipefail

###############################################################################
# Configuration (override via environment if desired)
###############################################################################
AUR_URL="${YAY_AUR_URL:-https://aur.archlinux.org/yay.git}"
BUILD_DIR="${YAY_BUILD_DIR:-$HOME/.cache/yay-build}"
BUILD_DEPS=(base-devel git go)

###############################################################################
# Helpers
###############################################################################
say()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
err()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; }
die()  { err "$*"; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

###############################################################################
# Guards
###############################################################################

# makepkg refuses to run as root, and building as root breaks file ownership.
if [[ $EUID -eq 0 ]]; then
  die "Do not run this script as root. Run it as a normal user with sudo access."
fi

have pacman || die "pacman not found — this script is for Arch Linux / Arch Linux ARM only."
have sudo   || die "sudo not found — install sudo first, or run the steps manually."

# Idempotent: bail out early if yay is already installed.
if pacman -Q yay >/dev/null 2>&1; then
  ok "yay already installed: $(pacman -Q yay | awk '{print $2}')"
  exit 0
fi

###############################################################################
# 1. Install build dependencies
###############################################################################
say "Syncing pacman databases..."
sudo pacman -Sy --noconfirm --needed

missing=()
for pkg in "${BUILD_DEPS[@]}"; do
  if ! pacman -Q "$pkg" >/dev/null 2>&1; then
    missing+=("$pkg")
  fi
done

if (( ${#missing[@]} > 0 )); then
  say "Installing build dependencies: ${missing[*]}"
  sudo pacman -S --noconfirm --needed "${missing[@]}"
else
  ok "Build dependencies already present: ${BUILD_DEPS[*]}"
fi

###############################################################################
# 2. Fetch the yay PKGBUILD from the AUR
###############################################################################
mkdir -p "$BUILD_DIR"

if [[ -d "$BUILD_DIR/yay/.git" ]]; then
  say "yay build dir exists — pulling latest PKGBUILD..."
  git -C "$BUILD_DIR/yay" pull --ff-only
else
  say "Cloning yay from the AUR ($AUR_URL)..."
  git clone --depth=1 "$AUR_URL" "$BUILD_DIR/yay"
fi

###############################################################################
# 3. Build and install yay with makepkg
###############################################################################
say "Building and installing yay (makepkg -si)..."
(
  cd "$BUILD_DIR/yay"
  makepkg -si --noconfirm --needed
)

###############################################################################
# 4. Verify
###############################################################################
if pacman -Q yay >/dev/null 2>&1; then
  ok "yay installed successfully: $(pacman -Q yay | awk '{print $2}')"
  say "Next steps:"
  say "  yay -S <aur-package>        # install an AUR package"
  say "  yay -Syua                   # update system + AUR packages"
  say "Build sources left in: $BUILD_DIR/yay"
else
  die "yay installation could not be confirmed. Review the makepkg output above."
fi
