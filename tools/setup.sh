#!/bin/sh
# Install what the build and the tests need on Debian or Ubuntu. P-Language must be checked out next to this repo.
#   tools/setup.sh
set -e
SUDO=; [ "$(id -u)" = 0 ] || SUDO=sudo
$SUDO apt-get update -q
$SUDO apt-get install -y -q qemu-system-x86 qemu-system-arm grub-pc-bin grub-efi-amd64-bin ovmf grub-common xorriso mtools acpica-tools gnupg openssl sbsigntool gdisk e2fsprogs swtpm libcairo2 fonts-inter fonts-jetbrains-mono \
  xvfb x11-apps imagemagick qemu-system-gui qemu-system-modules-opengl libgl1-mesa-dri
# tests/test_sound_files.py also needs ffmpeg, to make its files and to compare with: its group on GitHub installs that itself, since
# no other test wants it. Here: apt-get install ffmpeg. tests/test_stick.py and tests/test_os_stick.py likewise: dosfstools exfatprogs
# sleuthkit gdisk
# distributions that manage Python themselves refuse a plain pip install
python3 -m pip install -q numpy pillow cairosvg fonttools argon2-cffi cryptography virt-firmware pefile || python3 -m pip install -q --break-system-packages numpy pillow cairosvg fonttools argon2-cffi cryptography virt-firmware pefile
[ -x "$(dirname "$0")/../../P-Language/bootstrap/pc-x86_64" ] || echo "P-Language is missing: git clone https://github.com/hugoneale/P-Language next to this repo"
