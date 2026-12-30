#!/bin/sh
# Install what the build and the tests need on Debian or Ubuntu. P-Language must be checked out next to this repo.
#   tools/setup.sh
set -e
SUDO=; [ "$(id -u)" = 0 ] || SUDO=sudo
$SUDO apt-get update -q
$SUDO apt-get install -y -q qemu-system-x86 qemu-system-arm grub-pc-bin grub-efi-amd64-bin ovmf grub-common xorriso mtools acpica-tools gnupg openssl sbsigntool gdisk e2fsprogs libcairo2 fonts-inter fonts-jetbrains-mono \
  xvfb x11-apps imagemagick qemu-system-gui qemu-system-modules-opengl libgl1-mesa-dri
# distributions that manage Python themselves refuse a plain pip install
python3 -m pip install -q numpy pillow cairosvg fonttools argon2-cffi cryptography virt-firmware || python3 -m pip install -q --break-system-packages numpy pillow cairosvg fonttools argon2-cffi cryptography virt-firmware
[ -x "$(dirname "$0")/../../P-Language/bootstrap/pc-x86_64" ] || echo "P-Language is missing: git clone https://github.com/hugoneale/P-Language next to this repo"
