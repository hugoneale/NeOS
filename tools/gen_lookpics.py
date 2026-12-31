#!/usr/bin/env python3
"""The three pictures on the Look page of Settings: each theme's own background, taken from the simulator with every window closed.
Run after a theme's background has changed: tools/build_sim.sh && python3 tools/gen_lookpics.py  (writes assets/src/look-*.png)"""
import io, os, subprocess, sys
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT); sys.path.insert(0, 'tools')
import shot
for name, theme in (('lava', 0), ('marble', 2), ('soda', 3)):
    steps = [f'P 17 {theme}'] + shot.login() + ['R', 'K 27 0', 'M 1257 355', 'D 1257 355', 'R', 'U 1257 355', 'M 960 1079'] + ['T', 'R'] * 90 + ['S']
    p = subprocess.run(['build/neos-sim'], input=open('build/assets.bin', 'rb').read() + ('\n'.join(steps) + '\n').encode(), capture_output=True)
    im = Image.open(io.BytesIO(p.stdout[-(17 + 1920 * 1080 * 3):])).convert('RGB')
    im.crop((160, 90, 1760, 990)).resize((256, 144), Image.LANCZOS).save(f'assets/src/look-{name}.png', optimize=True)   # between the bars
