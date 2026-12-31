#!/usr/bin/env python3
"""The bridge to an online AI service as a person uses it (roadmap 5.7): the service, key and model in Settings (VEGA and agents, Online AI), and
the message that waits in the Task Manager's Circuits tab, clicked and typed in the simulator with the real agents
(tools/build_sim_agents.sh). Nothing can be sent here: there is no network thread. Pictures: build/bridge-ui-*.png.
Run: python3 tests/test_bridge_ui.py"""
import os, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
from shotlib import Sc
if subprocess.run(['sh', 'tools/build_sim_agents.sh'], capture_output=True).returncode: sys.exit('the simulator with the agents did not build')
SIM, data, fails = 'build/neos-sim-agents', open('build/assets.bin', 'rb').read(), 0
def go(s): return subprocess.run([SIM], input=data + ('\n'.join(shot.login() + s.c) + '\n').encode(), capture_output=True)
def run(name, s):
    global fails
    p = go(s); ok = p.returncode == 0
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + p.stderr.decode().strip().replace('\n', ' ')), flush=True)
    fails += not ok
def pic(name, s): shot.run((s.t(20).shot()).c, 'build/bridge-ui-' + name + '-', sim=SIM)
def at(s, win, ident):
    """the middle of control `ident` of window `win` as the screen stands after s, or None when it is not there"""
    for l in reversed(go(Sc_of(s.c + ['R', 'L'])).stderr.decode().split('\n')):
        try: k, x, y, w, h = map(int, l.split())
        except ValueError: continue
        if k == win << 12 | ident: return x + w // 2, y + h // 2
def Sc_of(c):
    s = Sc(); s.c = list(c); return s
def press(s, win, ident):
    p = at(s, win, ident)
    if not p: sys.exit('control %d:%d is not on the screen' % (win, ident))
    return Sc_of(s.c).click(*p).t(8)
def there(name, s, win, ident, want):
    global fails
    ok = (at(s, win, ident) is not None) == want
    print(('PASS ' if ok else 'FAIL ') + name, flush=True); fails += not ok
OFF, CLAUDE, OPENAI, GEMINI, KEY, REMOVE, MODEL = range(101, 108)
PAGE = next(int(l.split()[2]) for l in open('build/setmap.p') if l.startswith('const SP_ONLINE '))
SS_BK = 2 * 128 + 17                      # how much of a key is typed (apps/settings.p)
ALLOW, DENY, MORE = 14, 15, 16

# ---- Settings
net = Sc().app('sett').t(10); net.c += [f'o {PAGE}'] + ['T', 'R'] * 4
run('Settings: the online AI service is off', Sc_of(net.c).check(34, 0, 0))
there('and while it is off no field for a key is shown', net, 2, KEY, False)
one = press(net, 2, CLAUDE)
run('a press chooses Claude, without a key', Sc_of(one.c).check(34, 0, 1).check(34, 2, 0))
there('with no key there is nothing to remove', one, 2, REMOVE, False)
pic('nokey', Sc_of(one.c))
key = press(one, 2, KEY).typ('test-key-1234', 1)
run('a key that is being typed is not taken yet', Sc_of(key.c).check(34, 2, 0))
pic('typing', Sc_of(key.c))
key.key(13, 0, 4)
run('Enter hands it over', Sc_of(key.c).check(34, 2, 13).check(11, SS_BK, 0))
pic('on', Sc_of(key.c))
run('Remove takes it away again', press(key, 2, REMOVE).check(34, 2, 0))
run('a key with a space is not taken', press(one, 2, KEY).typ('two words', 1).key(13, 0, 4).check(34, 2, 0))
run('leaving out Enter and turning to another service drops what was typed', press(press(press(one, 2, KEY).typ('half', 1), 2, OPENAI), 2, KEY).key(13, 0, 4).check(34, 0, 2).check(34, 2, 0))
run('a model\'s name is typed over NeOS\'s own; an empty one brings it back', press(press(one, 2, MODEL).typ('claude-haiku-5-5', 1).key(13, 0, 4).check(34, 3, 16), 2, MODEL).key(13, 0, 4).check(34, 3, 15))
gem = press(one, 2, GEMINI)
run('Google Gemini, then Off', press(Sc_of(gem.c).check(34, 0, 3), 2, OFF).check(34, 0, 0))

# ---- the message that waits
def task(s): return s.app('task').t(10).key(9).key(9).key(9).t(4)
def repair(s): return s.typ('repair the crash', 1).key(13, 0, 60)
off = repair(task(Sc()))
run('with the service off the same job asks nothing about a message', Sc_of(off.c).check(34, 1, 0).check(30, 5, 0))
wait = repair(task(Sc_of(key.c)))
W = 3
run('with it on, the step that needs words puts its message before the user and waits', Sc_of(wait.c).check(34, 1, 1).check(30, 5, 1).t(200).check(34, 1, 1))
pic('message', Sc_of(wait.c))
there('Deny is there', wait, W, DENY, True)
run('the Task Manager turned to another tab stays there', Sc_of(wait.c).key(9).t(20).check(11, W * 128, 0))
# the window made as low as it goes: the message does not fit and takes pages
low = Sc_of(wait.c + ['R', 'M 700 735', 'T', 'R', 'D 700 735', 'T'] + [x for y in range(700, 420, -20) for x in ('M 700 %d' % y, 'T', 'R')] + ['U 700 440']).t(30)
pic('low', Sc_of(low.c))
there('in a low window Allow is not there before the last page', low, W, ALLOW, False)
last = Sc_of(low.c)
if at(last, W, ALLOW) is None:
    run('Ctrl and Enter on a page that is not the last does not allow it', Sc_of(last.c).key(13, 4, 6).check(34, 1, 1).check(30, 6, 0))
    for _ in range(8):
        if at(last, W, ALLOW) is not None: break
        last = press(last, W, MORE)
there('Allow is there once the last page is shown', last, W, ALLOW, True)
run('Allow allows it, once, and it is in the ledger', press(last, W, ALLOW).check(34, 1, 2).check(30, 6, 1).key(13, 4, 6).check(30, 6, 1))
run('typing on, and Enter, does not allow it', Sc_of(last.c).typ('a yes ok', 1).key(13, 0, 6).check(34, 1, 1).check(30, 6, 0))
run('Ctrl and Enter does', Sc_of(last.c).key(13, 4, 6).check(34, 1, 2).check(30, 6, 1))
no = press(last, W, DENY).t(60)
run('Deny: refused in the ledger, nothing allowed, and the job goes on without the words', Sc_of(no.c).check(34, 1, 0).check(30, 7, 1).check(30, 6, 0))
pic('denied', Sc_of(no.c))
print('bridge in the desktop: all passed' if not fails else '%d failed' % fails)
sys.exit(1 if fails else 0)
