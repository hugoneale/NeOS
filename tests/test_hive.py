#!/usr/bin/env python3
"""The Hive panel with the real agents behind it (build/neos-sim-agents, tools/build_sim_agents.sh): what Allow, Deny and the
one switch do, read from the agents' ledger. docs/RULES.md, rules 5 and 6: nothing an agent asks about runs before Allow, Deny
runs nothing, and with the switch off nothing runs at all.
Run: python3 tests/test_hive.py"""
import os, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
if subprocess.run(['sh', 'tools/build_sim_agents.sh'], capture_output=True).returncode:
    sys.exit('the simulator with the agents did not build')
SIM = 'build/neos-sim-agents'
data = open('build/assets.bin', 'rb').read()
fails = 0
def run(lines):
    return subprocess.run([SIM], input=data + ('\n'.join(shot.login() + ['R'] + lines) + '\n').encode(), capture_output=True)
def where(steps, ident, win):
    """the middle of control `ident` of window `win` (0: the shell's) as the screen stands after `steps`"""
    for l in reversed(run(steps + ['R', 'L']).stderr.decode().split('\n')):
        if len(l) == 25:
            k, x, y, w, h = map(int, l.split())
            if k == win << 12 | ident: return x + w // 2, y + h // 2
    raise SystemExit(f'control {win}:{ident} is not on the screen')
def press(steps, *path):
    for q in path:
        w, i = (0, q) if isinstance(q, int) else q
        x, y = where(steps, i, w)
        steps = steps + [f'M {x} {y}', f'D {x} {y}', 'R', f'U {x} {y}'] + ['T', 'R'] * 12
    return steps
def case(name, steps):
    global fails
    p = run(steps)
    ok = p.returncode == 0
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + p.stderr.decode().strip().replace('\n', ' ')))
    fails += not ok

# the shell's Hive button; in the panel (window 2): 4 the one switch, 5 Allow, 6 Deny, 8 back, 41.. an agent's row, 60 its job
HIVE, SWITCH, ALLOW, DENY, BACK, JOB = 200, (2, 4), (2, 5), (2, 6), (2, 8), (2, 60)
GREMLIN, WRENCH = (2, 42), (2, 43)
# the ledger (E 30 verdict count, E 31 tool count, E 32 0 the agent that waits): verdicts 5 asked, 6 approved, 7 refused, 12 the switch
ASKED, APPROVED, REFUSED, STOP = 5, 6, 7, 12
TESTRUN, SVCSTAT, REMOVE, AG_WRENCH = 7, 10, 13, 4

case('an agent\'s job button runs its job once', press([], HIVE, GREMLIN, JOB) + [f'E 31 {TESTRUN} 1', 'E 32 0 0'])
asked = press([], HIVE, WRENCH, JOB)
case('a step that must ask waits: the step before it ran, it did not', asked + [f'E 31 {SVCSTAT} 1', f'E 31 {REMOVE} 0', f'E 30 {ASKED} 1', f'E 32 0 {AG_WRENCH}'])
case('the question is on the Hive\'s first page too, and waiting runs nothing', press(asked, BACK) + ['T', 'R'] * 40 + [f'E 31 {REMOVE} 0', f'E 32 0 {AG_WRENCH}'])
case('Deny runs nothing and ends the question', press(asked, BACK, DENY) + [f'E 31 {REMOVE} 0', f'E 30 {REFUSED} 1', f'E 30 {APPROVED} 0', 'E 32 0 0'])
case('Allow runs the step once', press(asked, BACK, ALLOW) + ['T', 'R'] * 40 + [f'E 31 {REMOVE} 1', f'E 30 {APPROVED} 1', f'E 30 {REFUSED} 0', 'E 32 0 0'])
case('Allow in the agent\'s own conversation does the same', press(asked, ALLOW) + [f'E 31 {REMOVE} 1', f'E 30 {APPROVED} 1', 'E 32 0 0'])
stopped = press(asked, BACK, SWITCH)
case('the switch is written down, and with it off Allow runs nothing', stopped + [f'E 30 {STOP} 1'] + press(stopped, ALLOW)[len(stopped):] + [f'E 31 {REMOVE} 0', f'E 30 {APPROVED} 0'])
case('switched on again, the question can be answered', press(stopped, SWITCH, ALLOW) + [f'E 30 {STOP} 2', f'E 31 {REMOVE} 1'])
# the same question in the list behind the bell (shell/notelist.p) and under Quick settings: 363 Allow, 364 Deny
BELL, CTL, YES, NO = 320, 223, 363, 364
case('the question is behind the bell, and looking at it runs nothing', press(asked, BELL) + ['T', 'R'] * 40 + [f'E 31 {REMOVE} 0', 'E 35 2 1'])
case('Deny there runs nothing and ends the question', press(asked, BELL, NO) + [f'E 31 {REMOVE} 0', f'E 30 {REFUSED} 1', 'E 32 0 0', 'E 35 2 0'])
case('Allow there runs the step once', press(asked, BELL, YES) + ['T', 'R'] * 40 + [f'E 31 {REMOVE} 1', f'E 30 {APPROVED} 1', 'E 32 0 0'])
case('Allow under Quick settings does the same, and an agent that finishes with the Hive closed leaves a message', press(asked, CTL, YES) + ['T', 'R'] * 90 + [f'E 31 {REMOVE} 1', f'E 30 {APPROVED} 1', 'E 32 0 0', 'E 35 0 1'])
# where the job button is when it can be pressed: pressed there once the switch is off, it is dimmed and does nothing
x, y = where(press([], HIVE, GREMLIN), 60, 2)
off = press([], HIVE, SWITCH, GREMLIN)
case('with the switch off an agent\'s job button does nothing', off + [f'M {x} {y}', f'D {x} {y}', 'R', f'U {x} {y}'] + ['T', 'R'] * 12 + [f'E 31 {TESTRUN} 0', f'E 30 {STOP} 1'])
# and in the shell of the mode Project (pkg/modeai), with a project open: 28 Allow, 29 Deny, 3 the one switch
def key(c, m=0): return [f'K {c} {m}'] + ['T'] * 3 + ['R']
def project(steps): return steps + key(32, 1) + key(52) + ['T'] * 25 + ['R'] + sum((key(ord(c)) for c in 'Holiday'), []) + key(13) + ['T', 'R'] * 4
case('the question is in the projects shell too, and waiting runs nothing', project(asked) + ['T', 'R'] * 40 + [f'E 31 {REMOVE} 0', f'E 32 0 {AG_WRENCH}'])
case('Deny there runs nothing and ends the question', press(project(asked), (3, 29)) + [f'E 31 {REMOVE} 0', f'E 30 {REFUSED} 1', 'E 32 0 0'])
case('Allow there runs the step once', press(project(asked), (3, 28)) + ['T', 'R'] * 40 + [f'E 31 {REMOVE} 1', f'E 30 {APPROVED} 1', 'E 32 0 0'])
case('its switch stops every agent', press(project(asked), (3, 3)) + [f'E 30 {STOP} 1'])
print('hive: all passed' if not fails else f'hive: {fails} failed')
sys.exit(1 if fails else 0)
