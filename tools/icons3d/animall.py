"""Every icon moving: h is the pointer-over reaction (0..1), then a 12 step active loop. Icons with a drawing of their own in animate.py use it;
the others turn toward the viewer and sway in real 3D. Usage: animall.py OUT RES SAMPLES [cat/name,...]"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, lib, icons2, icons3, animate
OWN = {'more/moon': 'moon', 'apps/browser': 'browser', 'apps/files': 'files', 'apps/settings': 'settings', 'apps/vega': 'vega', 'agents/vega': 'vega', 'apps/getting_started': 'getting_started',
       'places/recycle_bin': 'recycle_bin', 'apps/terminal': 'terminal'}
NH, NA = 8, 12
HF = [int(v) for v in os.environ.get('HF', '0,1,2,3,4,5,6,7').split(',')]
AF = [int(v) for v in os.environ.get('AF', '0,1,2,3,4,5,6,7,8,9,10,11').split(',')]
def generic(fn, h, a, on):
    icons3.T = .5 - .5 * math.cos(2 * math.pi * a) if on else h
    fn()
    objs = [o for o in bpy.context.scene.objects if o.type in ('MESH', 'CURVE') and o.parent is None]
    s = math.sin(2 * math.pi * a) if on else 0
    k = .5 if on else h
    g = lib.group(objs, rot=(-7 * k, 0, -16 * k + 9 * s), loc=(0, -.1 * k, .05 * k + (.04 * math.sin(4 * math.pi * a) if on else 0)))
    g.scale = (1 + .05 * k,) * 3
if __name__ == '__main__':
    out, res, smp = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    want = sys.argv[4].split(',') if len(sys.argv) > 4 else None
    for cat, d in {**icons2.CATS, **icons3.CATS}.items():
        for n, fn in d.items():
            key = f'{cat}/{n}'
            if want and key not in want: continue
            os.makedirs(f'{out}/{key}', exist_ok=True)
            def draw(h, a, on):
                lib.setup(res, smp)
                if key in OWN: animate.ICONS[OWN[key]](h, a, on)
                else: generic(fn, h, a, on)
            for i in HF:
                if os.path.exists(f'{out}/{key}/h{i}.png'): continue
                t = i / (NH - 1); draw(t * t * (3 - 2 * t), 0, False); lib.render(f'{out}/{key}/h{i}.png')
            for i in AF:
                if os.path.exists(f'{out}/{key}/a{i:02d}.png'): continue
                draw(0, i / NA, True); lib.render(f'{out}/{key}/a{i:02d}.png')
            print('done', key, flush=True)
