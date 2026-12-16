#!/usr/bin/env python3
"""Records the full NeBoot demo as a screen capture: first-time NeSecure setup, encryption, boot menu, Bedrock,
Terminal, a real reboot into the NeSecure unlock screen, a wrong then a right password, NeOS and Exit.
Frames come from QEMU's own screendump of the guest display (no overlay, no edits)."""
import os, subprocess, sys, threading, time
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from qemu_driver import Q

OUT = sys.argv[1] if len(sys.argv) > 1 else 'build/neboot-demo.mp4'
DISK = 'build/demo-disk.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
FPS = 12
ff = subprocess.Popen(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '1024x768', '-r', str(FPS),
    '-i', '-', '-c:v', 'libx264', '-preset', 'medium', '-crf', '20', '-pix_fmt', 'yuv420p', '/tmp/neboot-video-only.mp4'], stdin=subprocess.PIPE)
q = Q(DISK, no_reboot=False)
stop = False
t_start = time.time()
def grab():
    n = 0
    last = None
    while not stop:
        try: q.cmd("screendump", filename="/dev/shm/nb.ppm")
        except Exception: pass
        try:
            im = Image.open('/dev/shm/nb.ppm').convert('RGB')
            if im.size != (1024, 768): im = im.resize((1024, 768))
            last = im.tobytes()
        except Exception:
            pass
        if last is None: continue
        if not q.alive(): time.sleep(0.05)
        due = int((time.time() - t_start) * FPS)
        while n <= due:
            ff.stdin.write(last); n += 1
        time.sleep(0.01)
th = threading.Thread(target=grab); th.start()

def wait(s): time.sleep(s)
def press(*k, w=0.8): q.key(*k); wait(w)

def scr(letter, n=1): q.wait_for(letter, n, 90)
A, B, C, D, E, F, G, H, I = 'ABCDEFGHI'
scr(B); wait(3)                                 # first boot: the drive has no NeSecure header, so it asks for a new password
q.typ('short', 0.1); q.press('ret', settle=2.5)  # too short: refused
for _ in range(5): q.press('backspace')
wait(0.5)
q.typ('NeOS-Quantum-2026', 0.1); wait(0.6); q.press('ret'); scr(C); wait(1.2)
q.typ('NeOS-Quantum-2027', 0.08); wait(0.5); q.press('ret', settle=3)   # confirmation differs: refused, start again
scr(B, 2); q.typ('NeOS-Quantum-2026', 0.1); wait(0.5); q.press('ret'); scr(C, 2); wait(1)
q.typ('NeOS-Quantum-2026', 0.08); wait(0.5); q.press('ret')              # set the password
scr(D); scr(E); wait(4)                          # key derivation, the whole drive is encrypted, then the NeBoot menu
q.press('down', settle=2.5); q.press('ret'); scr(G); wait(4); q.press('esc'); scr(E, 2); wait(1.5)   # Bedrock checks, back
q.press('down', settle=2.5); q.press('ret'); scr(F); wait(2)                                      # Terminal
for c in ('help', 'ver', 'drive'):
    q.typ(c, 0.1); wait(0.4); q.press('ret', settle=2)
q.typ('reboot', 0.1); wait(0.5); q.press('ret')                                                   # real machine reset
scr(A); wait(4)                                  # drive is encrypted now: NeSecure asks for the password at boot
q.typ('wrongpass', 0.1); wait(0.4); q.press('ret', settle=4)
q.typ('NeOS-Quantum-2026', 0.1); wait(0.5); q.press('ret'); scr(E, 3); wait(3)                 # unlocked
q.press('down', settle=2); q.press('up', settle=1.5); q.press('ret'); scr(H); wait(8); q.press('esc'); scr(E, 4); wait(1.5)  # NeOS
for _ in range(3): q.press('down', settle=1.8)
q.press('ret'); scr(I); wait(3)                  # Exit: power off
stop = True; th.join(); ff.stdin.close(); ff.wait(); q.close()
subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', '/tmp/neboot-video-only.mp4', '-i', sys.argv[2] if len(sys.argv) > 2 else '/mnt/project-files/p-type/neos-boot-chime.wav',
    '-filter_complex', '[1:a]adelay=700|700,apad[a]', '-map', '0:v', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-shortest', OUT], check=True)
print('wrote', OUT, round(time.time() - t_start), 's')
