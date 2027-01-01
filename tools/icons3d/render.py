import sys, os, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib, icons2, icons3
want = sys.argv[1]; res = int(sys.argv[2]); smp = int(sys.argv[3]); out = sys.argv[4]
for cat, d in {**icons2.CATS, **icons3.CATS}.items():
    os.makedirs(f'{out}/{cat}', exist_ok=True)
    for n, fn in d.items():
        if want != 'all' and f'{cat}/{n}' not in want.split(','): continue
        try:
            lib.setup(res, smp); fn(); lib.render(f'{out}/{cat}/{n}.png')
        except Exception:
            print('FAILED', cat, n); traceback.print_exc()
