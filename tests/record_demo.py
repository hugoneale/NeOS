#!/usr/bin/env python3
"""Records the full NeBoot demo as a 1920x1080 screen capture: first-time NeSecure setup, encryption, the boot menu,
Bedrock (responders check the drive, then Load into Normal OS plays the Lava Lamp Liquid start-up), the tiled
Terminal with its file manager, a real reboot into
NeSecure unlock, a wrong then a right password, the 5 s auto-boot into NeOS, and Exit.
Frames come from QEMU's own screendump of the guest display (no overlay, no edits)."""
import os, subprocess, sys, threading, time
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
from qemu_driver import Q

OUT = sys.argv[1] if len(sys.argv) > 1 else 'build/neboot-demo.mp4'
DISK = 'build/demo-disk.img'
subprocess.run([sys.executable, 'tools/mkdisk.py', DISK], check=True, stdout=subprocess.DEVNULL)
FRAMES = '/tmp/neboot-frames'
os.makedirs(FRAMES, exist_ok=True)
for f in os.listdir(FRAMES): os.remove(os.path.join(FRAMES, f))
q = Q(DISK, no_reboot=False)
stop = False
t_start = time.time()
shots = []   # (time, png) for every frame that changed: captured first, encoded afterwards, so capture never stalls the guest
def grab():
    last = None
    while not stop:
        t = time.time() - t_start
        try:
            q.cmd('screendump', filename='/dev/shm/nb.ppm')
            raw = Image.open('/dev/shm/nb.ppm').convert('RGB')
        except Exception:
            time.sleep(0.05); continue
        if raw.size != (1920, 1080): raw = raw.resize((1920, 1080))
        b = raw.tobytes()
        if b != last:
            p = os.path.join(FRAMES, '%05d.png' % len(shots))
            raw.save(p, compress_level=1); shots.append((t, p)); last = b
        time.sleep(0.03)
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
scr(D); scr(E); wait(2.5)                        # key derivation, the whole drive is encrypted, then the NeBoot menu
q.press('down', settle=2.5)                      # any key stops the 5 s auto-boot countdown
q.press('ret'); scr(G); wait(12)                 # Bedrock: Quack, Gremlin, Wrench and Town Crier check the drive read-only
q.press('right', settle=1.2); q.press('left', settle=1.2)
q.press('ret'); scr(H); wait(14)                 # Load into Normal OS: the morph-drawn start-up
q.press('esc'); scr(E, 2); wait(1.5)
q.press('down', settle=1.2); q.press('down', settle=1.5); q.press('ret'); scr(F); wait(2)   # Terminal
for c in ('help', 'drive'):
    q.typ(c, 0.1); wait(0.4); q.press('ret', settle=1.5)
q.press('f3', settle=1.5); q.press('ret', settle=1.2); q.press('down', settle=1.2)     # file manager tile: open boot/
q.press('backspace', settle=1); q.press('down', settle=0.8); q.press('ret', settle=1.5)  # back up, open bedrock/
q.press('f2', settle=1.2); q.typ('ver', 0.1); q.press('ret', settle=1.2)                # a third tile: master and stack
q.press('f3', settle=1.2); q.press('down', settle=0.6); q.press('down', settle=0.6); q.press('ret', settle=1.5)   # 2x2
for _ in range(4): q.press('tab', settle=0.5)                                       # focus goes round the tiles
q.press('f4', settle=1.2); q.press('f4', settle=1.2); q.press('f4', settle=1.5)      # close back to the first shell
q.typ('reboot', 0.1); wait(0.5); q.press('ret')                                                   # real machine reset
scr(A); wait(4)                                  # drive is encrypted now: NeSecure asks for the password at boot
q.typ('wrongpass', 0.1); wait(0.4); q.press('ret', settle=4)
q.typ('NeOS-Quantum-2026', 0.1); wait(0.5); q.press('ret'); scr(E, 3)                           # unlocked
scr(H, 2); wait(14)                              # no key pressed: NeOS auto-boots after 5 s
q.press('esc'); scr(E, 4); wait(1.5)
for _ in range(3): q.press('down', settle=1.5)
q.press('ret'); scr(I); wait(3)                  # Exit: power off
stop = True; th.join(); q.close()
end = time.time() - t_start
with open('/tmp/neboot-frames.txt', 'w') as f:
    for n, (t, p) in enumerate(shots):
        nxt = shots[n + 1][0] if n + 1 < len(shots) else end
        f.write("file '%s'\nduration %.4f\n" % (p, max(nxt - t, 0.001)))
    f.write("file '%s'\n" % shots[-1][1])
subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'concat', '-safe', '0', '-i', '/tmp/neboot-frames.txt',
    '-vf', 'fps=30', '-c:v', 'libx264', '-preset', 'slow', '-crf', '16', '-pix_fmt', 'yuv420p', '/tmp/neboot-video-only.mp4'], check=True)
subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', '/tmp/neboot-video-only.mp4', '-i', sys.argv[2] if len(sys.argv) > 2 else '/mnt/project-files/p-type/neos-boot-chime.wav',
    '-filter_complex', '[1:a]adelay=700|700,apad[a]', '-map', '0:v', '-map', '[a]', '-c:v', 'copy', '-c:a', 'aac', '-shortest', OUT], check=True)
print('wrote', OUT, round(end), 's of capture,', len(shots), 'distinct frames')
