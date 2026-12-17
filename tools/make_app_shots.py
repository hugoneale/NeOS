#!/usr/bin/env python3
"""Render the screenshots in docs/img/apps-*.png from the simulator."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from shotlib import Sc
O = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'docs/img/apps-')
def shot(name, s):
    import shot as sh
    sh.run(s.c, 'build/shots/_' + name)
    import glob
    fr = sorted(glob.glob('build/shots/_' + name + '[0-9]*.png'), key=lambda f: int(f.rsplit(name, 1)[1][:-4]))
    os.replace(fr[-1], O + name + '.png')
    for f in fr[:-1]: os.remove(f)
s = Sc().app('files').t(10).key(203, 0, 2).key(203, 0, 2).key(13, 0, 3).t(3).shot(); shot('files', s)
s = Sc().app('term').t(8)
for c in ['cd Documents', 'ls -l', 'cat todo.txt', 'echo NeOS > note.txt', 'calc (12.5+7.5)*3/4', 'tree ..']: s.typ(c, 1).key(13, 0, 2)
shot('terminal', s.t(4).shot())
s = Sc().app('term').t(8)
for c in ['cd Documents', 'edit welcome.txt']: s.typ(c, 1).key(13, 0, 3)
s.t(14).typ('NeOS: ', 1).t(4).shot(); shot('editor', s)
s = Sc().app('calc').t(8)
for ch in '12*3.5+7=': s.key(ord(ch), 0, 1)
for ch in '9/8=': s.key(ord(ch), 0, 1)
shot('calculator', s.t(4).shot())
s = Sc().app('term').t(8)
for c in ['cd Pictures', 'view sunset.nim']: s.typ(c, 1).key(13, 0, 3)
shot('viewer', s.t(30).shot())
s = Sc().app('files').app('calc').app('sett').app('task').t(60).shot(3); shot('taskmgr', s)
s = Sc().app('sett').t(6).click(280, 218).t(4).click(1080, 235).t(3).click(280, 310).t(4).shot(2); shot('settings-dark', s)
s = Sc().app('sett').t(6).click(280, 540).t(4).shot(2); shot('settings-about', s)
shot('start', Sc().key(255, 0, 25).shot(2))
