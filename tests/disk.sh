#!/bin/sh
# helper: tests/disk.sh PATH MB  -> raw zero image
dd if=/dev/zero of="$1" bs=1M count="$2" 2>/dev/null
