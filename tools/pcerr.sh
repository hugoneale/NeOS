#!/bin/sh
# show the source around a pc error line of the concatenated NeBoot build
cd "$(dirname "$0")/.."
cat boot/hw.p ../P-Language/lib/fx.p build/assets_gen.p build/texts.p shell/text.p shell/wm.p shell/ui.p shell/input.p boot/crypto.p boot/gfx.p boot/ui.p boot/term.p boot/main.p > /tmp/all.p
awk -v L=$1 'NR<=L && /^fn /{f=$0} NR>=L-4 && NR<=L+1{print NR": "$0} NR==L{print "IN: " f}' /tmp/all.p
