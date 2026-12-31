#!/usr/bin/env python3
"""Writes a small RAM disk (cpio, uncompressed) for the Linux guest test: a static busybox, /dev/console and an /init that
says it runs, does a sum, and asks for a restart.   tools/mkinitrd_twin.py busybox out.cpio"""
import sys
def ent(name, mode, data=b'', rdev=(0, 0), ino=[0]):
    ino[0] += 1
    n = name.encode() + b'\0'
    h = b'070701' + b''.join(b'%08X' % x for x in (ino[0], mode, 0, 0, 1, 0, len(data), 0, 0, rdev[0], rdev[1], len(n), 0))
    out = h + n
    out += b'\0' * (-len(out) % 4)
    out += data + b'\0' * (-len(data) % 4)
    return out
INIT = b"""#!/bin/busybox sh
/bin/busybox echo "NeOS-TWIN: Linux user space is running"
/bin/busybox uname -srm
/bin/busybox echo "NeOS-TWIN: 6 times 7 is $((6*7))"
/bin/busybox mount -t devtmpfs dev /dev
if [ -b /dev/vda ]; then
  /bin/busybox echo "NeOS-TWIN: a drive is here"
  /bin/busybox mkdir /mnt
  /bin/busybox mount -t ext4 /dev/vda /mnt && /bin/busybox echo "NeOS-TWIN: its file system opened"
  /bin/busybox echo "NeOS-TWIN: the file NeOS left says: $(/bin/busybox cat /mnt/hello.txt)"
  /bin/busybox echo "NeOS-TWIN: big file: $(/bin/busybox md5sum < /mnt/big.bin)"
  /bin/busybox echo "TWIN-WROTE-$((6*7))" > /mnt/from-linux.txt
  /bin/busybox sync
  /bin/busybox umount /mnt && /bin/busybox echo "NeOS-TWIN: closed cleanly"
else
  /bin/busybox echo "NeOS-TWIN: no drive"
fi
if /bin/busybox ifconfig eth0 10.0.2.16 netmask 255.255.255.0 up 2>/dev/null; then
  /bin/busybox echo "NeOS-TWIN: a network card is here"
  /bin/busybox ping -c 1 -W 5 10.0.2.15 >/dev/null 2>&1 && /bin/busybox echo "NeOS-TWIN: NeOS answers ping"
  if /bin/busybox ping -c 1 -W 2 10.0.2.2 >/dev/null 2>&1; then
    /bin/busybox echo "NeOS-TWIN: OUTSIDE REACHED"
  else
    /bin/busybox echo "NeOS-TWIN: nothing outside NeOS answers"
  fi
  /bin/busybox mkdir /www
  /bin/busybox echo "served by Linux, $((6*7))" > /www/hello.txt
  /bin/busybox httpd -p 8080 -h /www && /bin/busybox echo "NeOS-TWIN: web server started"
  /bin/busybox echo "NeOS-TWIN: said to port 8081: $(/bin/busybox nc -l -p 8081 < /dev/null)"
else
  /bin/busybox echo "NeOS-TWIN: no network card"
fi
if read -t 5 line; then
  /bin/busybox echo "NeOS-TWIN: a line was typed: $line"
  eval "$line"
fi
/bin/busybox reboot -f
"""
bb = open(sys.argv[1], 'rb').read()
o = ent('dev', 0o40755) + ent('dev/console', 0o20600, rdev=(5, 1)) + ent('bin', 0o40755) + ent('bin/busybox', 0o100755, bb)
o += ent('init', 0o100755, INIT) + ent('TRAILER!!!', 0)
open(sys.argv[2], 'wb').write(o + b'\0' * (-len(o) % 512))
