#!/usr/bin/env python3
"""Roadmap 5.2: the language model proposes the agents' tools. Runs the 20 fixed requests of tests/agent_requests.txt through the same
code as the desktop (tools/build_agentlm.sh: agx_ask, vega_tick, agx_tick) and reports how many got the right tool, how many of
those also the right number, how many fell back to the fixed steps, and the time a step takes.
  python3 tests/test_agent_model.py                      no model: every request must fall back to the fixed steps (seconds)
  AI_MODEL=model.nem python3 tests/test_agent_model.py   the real model (about 2 minutes a request on one core; JOBS=4 runs four at once)
The score is reported, not required: the test fails only when the machinery does (no answer, a tool of another agent run, a
tool run without the user being asked). Results go to build/agent-model.txt."""
import os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
MODEL = os.environ.get('AI_MODEL')
env = dict(os.environ, PTYPE=os.environ.get('PTYPE', '../P-Language'))
subprocess.run(['tools/build_agentlm.sh'], check=True, env=env, stdout=subprocess.DEVNULL)
subprocess.run([sys.executable, 'tools/genagents.py', 'build/agenttexts.p'], check=True)
# tool ids by name, from the harness itself
import re
ids = {int(m[2]): m[1].lower() for m in re.finditer(r'^const TL_(\w+) (\d+)$', open('ai/agent.p').read(), re.M)}
tname = dict(re.findall(r'\("T_(\w+)", "(\w+)"\)', open('tools/genagents.py').read()))
TOOL = {i: tname[k.upper()] for i, k in ids.items()}
OWNER = {0: {'journal_read', 'repro', 'bisect'}, 1: {'test_run', 'fuzz', 'gate'}, 2: {'svc_status', 'svc_restart', 'pkg_install', 'pkg_remove', 'sandbox'},
         3: {'notify', 'summarise'}, 4: {'diagnose', 'draft_driver', 'stage_driver', 'modprobe'}}
ASKS = {'pkg_install', 'pkg_remove', 'stage_driver'}
NAMES = ['Quack', 'Gremlin', 'Wrench', 'Town Crier', 'Sparkplug']
reqs = [l.rstrip('\n').split('|') for l in open('tests/agent_requests.txt') if l.strip() and not l.startswith('#')]
assert len(reqs) == 20
if MODEL:
    if os.path.realpath(MODEL) != os.path.realpath('/tmp/neos.nem'):
        if os.path.lexists('/tmp/neos.nem'): os.remove('/tmp/neos.nem')
        os.symlink(os.path.abspath(MODEL), '/tmp/neos.nem')

def ask(r):
    t0 = time.time()
    out = subprocess.run(['build/agentlm-test'], input=('%s %s\n' % (r[0], r[1])).encode(), capture_output=True).stdout.decode().split('\n')
    q = [int(x) for x in out[0].split()[1:]] if out and out[0].startswith('Q ') else None
    return q, (out[1][2:] if len(out) > 1 else ''), time.time() - t0

# ---- two simple baselines, for rule 8 of docs/RULES.md (a learned part is measured against a simple method)
# 1 the fixed steps: always the tool the agent's Run button used before there was a model
# 2 shared words: the tool whose name and description share the most words with the request; a tie goes to the fixed steps' tool
FIXED = {0: 'repro', 1: 'test_run', 2: 'svc_status', 3: 'summarise', 4: 'diagnose'}
DESC = dict(re.findall(r'\("D_(\w+)", "([^"]*)"\)', open('tools/genagents.py').read()))
STOP = set('the a an of to for and or is it its me my this that what which with from on in all be get should give show tell'.split())
def words(t): return {w[:-1] if w.endswith('s') and len(w) > 3 else w for w in re.findall(r'[a-z0-9]+', t.lower().replace('_', ' ')) if w not in STOP and (len(w) > 2 or w.isdigit())}
KEY = {v: k for k, v in tname.items()}
def by_words(ag, text):
    best, bn = FIXED[ag], 0
    for t in sorted(OWNER[ag]):
        n = len(words(text) & (words(t) | words(DESC[KEY[t]])))
        if n > bn: best, bn = t, n
    return best
base_fixed = sum(FIXED[int(r[0])] == r[2] for r in reqs)
base_words = sum(by_words(int(r[0]), r[1]) == r[2] for r in reqs)
print('baselines, right tool of 20: the fixed steps %d, shared words %d' % (base_fixed, base_words), flush=True)

jobs = int(os.environ.get('JOBS', '1'))
with ThreadPoolExecutor(jobs) as ex: res = list(ex.map(ask, reqs))
fails, lines = [], []
right = right_num = fell = 0
steps = secs = 0
for r, (q, ans, dt) in zip(reqs, res):
    ag = int(r[0])
    if q is None:
        fails.append('no result for: ' + r[1]); continue
    _, how, tool, a, a2, pt, at, result, pend, ticks = q
    name = TOOL.get(tool, '-')
    if not MODEL:
        if how != 2: fails.append('without a model the fixed steps must run: ' + r[1])
        continue
    if how == 1:
        if name not in OWNER[ag]: fails.append('%s ran a tool that is not its own: %s' % (NAMES[ag], name))
        if pend == 0: fails.append('%s was run without asking the user, though the model chose it' % name)
        want = r[3].split()
        okt = name == r[2]
        okn = okt and (r[3] == '-' or ([str(a), str(a2)][:len(want)] == want))
        right += okt; right_num += okn
        verdict = 'right' if okn else 'right tool, wrong number' if okt else 'WRONG'
    else:
        fell += 1; verdict = 'no tool named, fixed steps ran'
    steps += ticks; secs += dt
    lines.append('%-10s %-68s wanted %-12s %-4s model said "%s" -> %s (%d steps, %.0f s)' % (NAMES[ag], r[1], r[2], r[3], ans.strip('| '), verdict, ticks, dt))
if MODEL:
    lines.append('')
    lines.append('right tool: %d of 20      right tool and number: %d of 20      no tool named (fixed steps ran): %d      wrong tool: %d' % (right, right_num, fell, 20 - right - fell))
    lines.append('simple methods on the same 20, right tool: always the fixed steps\' tool %d, most shared words %d' % (base_fixed, base_words))
    lines.append('speed: %.2f s a step with %d at once on this machine (%d cores), %.0f s a request on average' % (secs / max(steps, 1), jobs, os.cpu_count(), secs / 20))
    open('build/agent-model.txt', 'w').write('\n'.join(lines) + '\n')
    print('\n'.join(lines))
else:
    print('no model (set AI_MODEL): all 20 requests fell back to the fixed steps' if not fails else '')
for f in fails: print('FAIL ' + f)
print('FAILED %d' % len(fails) if fails else 'agent model test passed')
sys.exit(1 if fails else 0)
