#!/usr/bin/env python3
"""Manifests, circuits, the router and the usage log (ai/circuit.p; roadmap 5.6, C.1 to C.4), as a Linux program.
  build/circuit-test       the manifests and circuits of the NeOS image, and a few small test circuits after them
  build/circuit-test-bad   the same code with faulty manifests and circuits only (tests/circuit_bad.txt)
The 50 requests of tests/router_requests.txt are routed and the share sent to the right circuit is printed.
Run: python3 tests/test_circuits.py   (PTYPE=path/to/P-Language, default ../P-Language)"""
import os, re, subprocess, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(ROOT)
env = dict(os.environ, PTYPE=os.environ.get('PTYPE', '../P-Language'))
subprocess.run(['tools/build_circuits.sh'], check=True, env=env, stdout=subprocess.DEVNULL)

class Out:
    """what the test program printed, in order: V id value, and R id text"""
    def __init__(self, text):
        self.ev = []
        for m in re.finditer(r'^V (\d+) (-?\d+)$|^R (\d+)\n(.*?)\n?^\.$', text, re.M | re.S):
            self.ev.append(('V', int(m[1]), int(m[2])) if m[1] else ('R', int(m[3]), m[4]))
    def v(self, id, nth=-1): return [e[2] for e in self.ev if e[0] == 'V' and e[1] == id][nth]
    def vs(self, id): return [e[2] for e in self.ev if e[0] == 'V' and e[1] == id]
    def r(self, id, nth=-1): return [e[2] for e in self.ev if e[0] == 'R' and e[1] == id][nth]
    def steps(self, nth=-1): return [self.v(100 + i, nth) for i in range(16)]
def run(cmds, prog='build/circuit-test'):
    p = subprocess.run([prog], input=('\n'.join(cmds) + '\n').encode(), capture_output=True)
    assert p.returncode == 0, 'the test program stopped: %d' % p.returncode
    return Out(p.stdout.decode())
fails = 0
def ok(name, cond):
    global fails
    print(('PASS ' if cond else 'FAIL ') + name, flush=True)
    if not cond: fails += 1

# ids as in ai/agent.p
ECHO, QUACK, GREMLIN, WRENCH, HERALD, SPARK = 1, 2, 3, 4, 5, 6
T = dict(echo=1, crash=2, danger=3, journal_read=4, repro=5, bisect=6, test_run=7, fuzz=8, gate=9, svc_status=10, svc_restart=11,
         pkg_install=12, pkg_remove=13, sandbox=14, notify=15, summarise=16, diagnose=17, draft_driver=18, stage_driver=19, modprobe=20)
NOTOWNER, NOTINCIRC, STOPPED, DENIED, NOTACTIVE = 4, 10, 9, 2, 3
o = run(['i', 'e'])
NAMES = [o.r(10 + i) for i in range(o.v(31))]
C = {n: i for i, n in enumerate(NAMES)}

# ------------------------------------------------------------------ what was read at start
ok('the five circuits of the image and every manifest are read without a refusal', o.v(30) == 0 and NAMES[:5] == ['brief', 'check', 'driver', 'repair', 'services'])
ok('a circuit has its title and its steps from its file', o.r(20 + C['repair']) == 'Repair after a crash' and o.v(60 + C['repair']) == 9 and o.v(60 + C['driver']) == 5)

# ------------------------------------------------------------------ manifests (roadmap 5.6)
def mask(*names): return sum(1 << T[n] for n in names)
o = run(['i'] + ['g %d' % a for a in range(1, 7)])
ok('each agent has the mandate and the tools its manifest gives, and nothing else',
   o.vs(40) == [2, 3, 3, 3, 2, 3] and o.vs(41) == [mask('echo', 'crash', 'danger'), mask('journal_read', 'repro', 'bisect'), mask('test_run', 'fuzz', 'gate'),
   mask('svc_status', 'svc_restart', 'pkg_install', 'pkg_remove', 'sandbox'), mask('notify', 'summarise'), mask('diagnose', 'modprobe', 'draft_driver', 'stage_driver')])
o = run(['i', 'g %d' % QUACK, 'c %d %d 1 0' % (QUACK, T['svc_restart']), 'c %d %d 0 0' % (QUACK, T['stage_driver']), 'c %d %d 4 0' % (QUACK, T['journal_read']), 'l'])
ok('an agent cannot call a tool its manifest does not list: refused, written to the ledger, and its own tool still runs', o.vs(4) == [NOTOWNER, NOTOWNER, 0] and o.v(24) == 2)
b = run(['i', 'e'] + ['g %d' % a for a in range(1, 7)] + ['c %d %d 1 0' % (WRENCH, T['svc_restart']), 'c %d %d -1 0' % (WRENCH, T['svc_status'])], 'build/circuit-test-bad')
ok('a manifest that asks for mandate 4, names an unknown tool or has a line the reader does not know gives its agent nothing: it cannot wake',
   [b.vs(40)[i] for i in (1, 2, 4)] == [0, 0, 0] and [b.vs(41)[i] for i in (1, 2, 4)] == [0, 0, 0] and [b.vs(43)[i] for i in (1, 2, 4)] == [0, 0, 0])
ok('a second manifest for the same agent adds nothing: the tool it asked for is refused, the first manifest\'s tool runs', b.vs(41)[3] == mask('svc_status') and b.vs(4) == [NOTOWNER, 0])
bn = [b.r(10 + i) for i in range(b.v(31))]
ok('a circuit that names a tool outside its agent\'s manifest, an agent with no manifest, a misspelt tool, an unknown line or a gate with nothing behind it is taken out whole (%d refusals in all)' % b.v(30),
   bn == ['sneak', 'orphan', 'good'] and [b.v(60), b.v(61), b.v(62)] == [0, 0, 1] and b.v(30) == 9)
b = run(['i', 'b 0 3', 'b 2 3', 'r', 's'], 'build/circuit-test-bad')
ok('a circuit that was taken out cannot be started; the whole one runs', b.vs(1) == [1, 0] and b.v(10) == 4)

# ------------------------------------------------------------------ circuits (roadmap C.1)
REPAIR = ['i', 'k 5000 1767027000', 'b %d 3' % C['repair'], 'r', 's', 'G']
o = run(REPAIR + ['o'])
rep = o.r(1)
ok('repair runs to its gate: the log read, the crash named, what changed found, the services listed, then it waits for a yes before the restart',
   o.v(2) == 1 and o.v(10) == 2 and o.v(11) == 5 and o.v(14) == WRENCH and o.steps()[:9] == [2, 2, 5, 2, 2, 3, 0, 0, 0]
   and 'in nvme_exec' in rep and 'nvme.p (matches the faulting module)' in rep and 'storaged FAILED' in rep and o.v(173) == 2)
o = run(REPAIR + ['y', 'r', 's', 'G', 'o', 'l'])
rep = o.r(1)
ok('after the yes the service is restarted, the self tests are clean, the brief is written and the user is told: finished',
   o.v(3) == 0 and o.v(10) == 4 and o.steps()[:9] == [2, 2, 5, 2, 2, 2, 2, 2, 2] and o.v(173) == 1 and 'restarted service storaged' in rep
   and 'failed: 0' in rep and 'toast: The repair has finished' in rep and rep.rstrip().endswith('Finished.') and o.v(172) == 1)
ok('the ledger has the circuit\'s start and end, the question, and its chain is whole', o.v(22) == 2 and o.v(23) == 1 and o.v(21) == 0)
o = run(REPAIR + ['n', 'r', 's', 'G', 'o'])
ok('a no at the gate stops the circuit there: the service is not restarted and no later step runs',
   o.v(3) == DENIED and o.v(10) == 5 and o.v(12) == 1 and o.steps()[:9] == [2, 2, 5, 2, 2, 6, 0, 0, 0] and o.v(173) == 2 and 'you said no at the gate' in o.r(1))

# the gate cannot be skipped: every way round it that the harness offers
o = run(REPAIR + ['r', 'p', 'c %d %d 1 0' % (WRENCH, T['svc_restart']), 'g %d' % GREMLIN, 'c %d %d 0 0' % (GREMLIN, T['test_run']), 'x %d' % WRENCH, 't 0', 'r', 's', 'G', 'l'])
ok('at the gate: running on, asking for the next step, calling the gated tool or a later one directly, running the agent\'s task again all change nothing',
   o.vs(2)[1:] == [1, 1] and o.v(5) == 0 and o.vs(4) == [NOTACTIVE, NOTINCIRC] and o.v(43) == 1 and o.v(10) == 2 and o.v(11) == 5 and o.v(173) == 2 and o.v(14) == WRENCH)
o = run(REPAIR + ['z 1', 'y', 'G', 's', 'z 0', 'y', 'r', 's', 'G'])
ok('at the gate with all agents stopped a yes is not taken; once they may work again the same yes runs the step', o.vs(3) == [STOPPED, 0] and o.vs(173)[1:] == [2, 1] and o.v(10) == 4)
# a gate that makes its step ask is the harness's own verdict: it holds for a tool the agent could otherwise run unasked
ok('the gated step is a tool Wrench may run unasked (level 3, mandate 3): it asked because of the gate alone', run(['i', 'c %d %d 0 0' % (WRENCH, T['svc_restart'])]).v(4) == 3)   # 3: not active, the mandate was not the reason
o = run(['i', 'g %d' % WRENCH, 'c %d %d 1 0' % (WRENCH, T['svc_restart']), 'G'])
ok('(outside a circuit the same call runs without a question)', o.v(4) == 0 and o.v(173) == 1)

# while a circuit runs only its current step can be called
J = T['journal_read']
o = run(['i', 'b %d 3' % C['repair'], 'p', 'c %d %d 0 0' % (QUACK, T['repro']), 'c %d %d 99 0' % (QUACK, J), 'c %d %d 12 1' % (QUACK, J), 'g %d' % WRENCH, 'c %d %d -1 0' % (WRENCH, T['svc_status']),
         'g %d' % ECHO, 'c %d %d 5 0' % (ECHO, T['echo']), 'x %d' % QUACK, 'c %d %d 12 0' % (QUACK, J), 's', 'l'])
ok('a tool the circuit does not list at this step is refused: another tool of the same agent, the right tool with other numbers, another agent\'s tool',
   o.v(5) == QUACK and o.vs(4)[:5] == [NOTINCIRC] * 5 and o.v(6) == 0 and o.steps()[0] == 2)
ok('and the step itself runs once: asked for a second time it is refused too (%d refusals in the ledger)' % o.v(24), o.vs(4)[5] == NOTINCIRC and o.v(24) == 6)
o = run(['i', 'b %d 3' % C['repair'], 'b %d 3' % C['brief'], 'r', 'b %d 3' % C['brief'], 'y', 'r', 'b %d 3' % C['brief'], 'r', 's'])
ok('one circuit at a time: a second one is not started while one runs or waits at its gate, and is once it has ended', o.vs(1) == [0, 2, 2, 0] and o.v(10) == 4)

# a step with nothing to do is passed over with its gate
o = run(['i', 'S 1 1', 'b %d 3' % C['repair'], 'r', 's', 'o', 'l'])
ok('with no failed service the restart is passed over and nothing is asked: the circuit runs to its end', o.v(2) == 0 and o.v(10) == 4 and o.steps()[5] == 5 and o.v(23) == 0 and 'nothing to do, skipped' in o.r(1))

# the driver circuit
DRV = ['i', 'b %d 3' % C['driver'], 'r', 's', 'G']
o = run(DRV + ['o'])
ok('draft a driver: drafted, the checker fuzzed, the gate passed, then it waits for a yes before staging; nothing is staged yet',
   o.v(2) == 1 and o.steps()[:5] == [2, 2, 2, 3, 0] and o.v(170) == 1 and o.v(171) == 0 and 'drafted driver vtimer' in o.r(1) and 'gate passed' in o.r(1))
o = run(DRV + ['y', 'r', 's', 'G', 'o'])
ok('after the yes the draft is staged for the inactive slot and the user is told', o.v(10) == 4 and o.v(171) > 1000 and 'staged for the inactive slot' in o.r(1) and 'toast: A driver draft is staged' in o.r(1))
o = run(DRV + ['P 40 65', 'y', 'r', 's', 'G', 'o'])
ok('a draft changed while the circuit waited is refused at staging, and the circuit stops there: nothing staged, the user is not told it was',
   o.v(10) == 5 and o.v(12) == 2 and o.steps()[:5] == [2, 2, 2, 4, 0] and o.v(171) == 0 and 'changed after the gate' in o.r(1) and 'toast' not in o.r(1))
o = run(DRV + ['n', 'r', 's', 'G'])
ok('a no stages nothing', o.v(10) == 5 and o.v(12) == 1 and o.v(171) == 0)

# kinds of step, limits, failures (the small test circuits)
def end(name, extra=()):
    o = run(['i', 'b %d 3' % C[name]] + list(extra) + ['r', 's', 'o', 'l'])
    return o.v(10), o.v(12), o.steps()[:4], o.r(1), o
st, why, steps, rep, _ = end('t-clean')
ok('a `clean` step whose result is not 0 stops the circuit; the step after it does not run', (st, why, steps[:3]) == (5, 2, [2, 4, 0]) and 'did not pass' in rep)
st, why, steps, rep, _ = end('t-check')
ok('a `check` step whose result is not above 0 stops the circuit', (st, why, steps[:3]) == (5, 2, [2, 4, 0]))
st, why, steps, rep, o = end('t-crash')
ok('a tool that fails stops the circuit, and the next circuit still runs', (st, why, steps[:2]) == (5, 3, [4, 0]) and run(['i', 'b %d 3' % C['t-crash'], 'r', 'b %d 3' % C['brief'], 'r', 's']).v(10) == 4)
st, why, steps, rep, _ = end('t-limit')
ok('a circuit stops at its step limit', (st, why, steps[:3]) == (5, 5, [2, 2, 0]) and 'step limit' in rep)
st, why, steps, rep, _ = end('t-danger')
ok('a step above the agent\'s mandate is refused by the harness and the circuit stops', (st, why, steps[:2]) == (5, 4, [4, 0]))
o = run(['i', 'z 1', 'b %d 3' % C['brief'], 'z 0', 'b %d 3' % C['repair'], 'p', 'z 1', 'x %d' % QUACK, 't 9', 's'])
ok('with all agents stopped no circuit starts, and one that runs stops at its next step', o.vs(1) == [6, 0] and o.v(6) == STOPPED and o.v(10) == 5 and o.v(12) == 6)
o = run(['i', 'b %d 3' % C['repair'], 'p', 'a 8', 's', 'b %d 3' % C['brief'], 'r', 's'])
ok('the user can stop a circuit that runs; the next one starts', o.v(10, 0) == 5 and o.v(12, 0) == 8 and o.v(10) == 4)

# ------------------------------------------------------------------ words from a model (roadmap C.4)
o = run(['i', 'b %d 3' % C['t-say'], 'p', 'x 1', 'p', 's', 'm 128 40 120000', 'p', 'x 1', 'p', 'M', 'p', 's', 'o', 'G', 'u'])
log = o.r(2)
ok('a `say` step waits for the model; its words join the report marked as the model\'s, and the job goes on',
   o.vs(5) == [1, -1, 1, -1, 0] and o.v(10, 0) == 3 and o.steps(0)[1] == 7 and o.v(10) == 4 and 'echo: (language model) Battery is low.' in o.r(1))
ok('the usage log shows the model call with its tokens and time, the step that got no model, and the totals of the job',
   ' say 2 echo model 128+40 tokens 120000ms' in log and ' say 4 echo no model' in log and 'model calls 1 120000ms' in log and o.v(174) == 1 and o.v(175) == 120000)
o = run(['i', 'b %d 3' % C['check'], 'r', 'b %d 3' % C['brief'], 'r', 'b %d 3' % C['services'], 'r', 'y', 'r', 'G', 'u'])
ok('a job with no `say` step makes no model call: check, brief and services', o.v(176) == 0 and o.r(2).count('model calls 0 0ms') == 3 and ' say ' not in o.r(2))
o = run(['i', 'b %d 3' % C['t-say'], 'p', 'x 1', 'p', 'c 1 1 2 0', 'p', 's'])
ok('while the model is asked nothing else runs', o.v(4) == NOTINCIRC and o.v(10) == 3)

# ------------------------------------------------------------------ the usage log (roadmap C.2)
o = run(['i', 'k 1000 1767027000', 'q My computer just crashed, can you find out why?', 'b %d 1' % C['repair'], 'r', 'k 4200 1767027003', 'y', 'r', 'u', 'f'])
log = o.r(2).rstrip('\n').split('\n')
ok('a job in the log: when, the circuit, how it was chosen, the request', log[0] == 'job 1 at 1767027000 circuit repair by rule: My computer just crashed, can you find out why?')
ok('each step with its agent, tool, number and result; the step passed over; the user\'s answer; the end with steps and time',
   ' step 1 quack journal_read 12 = 9 0ms' in log and ' say 3 quack no model' in log and ' step 6 wrench svc_restart 1 asked: yes' in log
   and ' step 6 wrench svc_restart 1 = 1 3200ms' in log and log[-1] == ' end done 9 steps 3200ms model calls 0 0ms')
ok('after forgetting, nothing of the log or the request is left in memory', o.v(15) == 0 and o.v(50) == 0)

# a week of use, then the same week run again from nothing but the log
WEEK = [  # (seconds into the week, a request or a circuit started by hand, the answers at its gates)
    (9 * 3600, 'q', 'My computer just crashed, can you find out why?', 'n'),
    (9 * 3600 + 400, 'q', 'Which services are running?', 'y'),
    (86400 + 8 * 3600, 'q', 'Give me the daily brief.', ''),
    (86400 + 9 * 3600, 'q', 'Make it blue.', ''),                      # no circuit: asked back, the user picks none
    (2 * 86400 + 10 * 3600, 'q', 'Write a driver for the new timer card.', 'y'),
    (2 * 86400 + 11 * 3600, 'q', 'Do the thing.', ''),                  # asked back, the user picks "check"
    (3 * 86400 + 7 * 3600, 'h', 'check', ''),
    (3 * 86400 + 20 * 3600, 'q', 'why did it crash', ''),
    (4 * 86400 + 9 * 3600, 'q', 'Draft the driver for this hardware and get it ready to try.', 'n'),
    (5 * 86400 + 9 * 3600, 'h', 'services', ''),
    (5 * 86400 + 12 * 3600, 'q', 'Run all the tests.', ''),
    (6 * 86400 + 8 * 3600, 'q', 'What happened today?', ''),
    (6 * 86400 + 18 * 3600, 'h', 't-say', ''),
]
T0 = 1767000000
def week_cmds():
    cmds = ['i']
    for at, kind, what, answers in WEEK:
        cmds.append('k %d %d' % (at * 1000, T0 + at))
        if kind == 'h': cmds.append('b %d 3' % C[what])
        else:
            cmds.append('q ' + what)
            c = route(what)
            if c is None:
                cmds.append('Q')
                if what == 'Do the thing.': cmds += ['q ' + what, 'b %d 2' % C['check']]
                else: continue
            else: cmds.append('b %d 1' % c)
        if what == 't-say': cmds += ['p', 'x 1', 'p', 'm 90 30 60000', 'p', 'x 1', 'p', 'M']
        cmds.append('r')
        for a in answers: cmds += [a, 'r']
    return cmds + ['u']
def route(text):
    r = run(['i', 'q ' + text]).v(7)
    return r - 1 if r else None
first = run(week_cmds()).r(2)
def replay_cmds(log):
    """the commands that run the logged jobs again: nothing here comes from anywhere but the log's own lines"""
    cmds, lines, pending = ['i'], log.split('\n'), None
    for i, l in enumerate(lines):
        m = re.match(r'job \d+ at (\d+) circuit (\S+) by (rule|asking|hand): (.*)$', l)
        if m:
            at = int(m[1]) - T0
            cmds.append('k %d %d' % (at * 1000, int(m[1])))
            if m[4]: cmds.append('q ' + m[4])
            cmds.append('b %d %d' % (C[m[2]], {'rule': 1, 'asking': 2, 'hand': 3}[m[3]]))
            cmds.append('r'); continue
        m = re.match(r'asked which circuit: (.*)$', l)
        if m: cmds += ['q ' + m[1], 'Q']; continue
        m = re.match(r' step \d+ \S+ \S+ -?\d+ asked: (yes|no)$', l)
        if m: cmds += [m[1][0], 'r']; continue
        m = re.match(r' say \d+ \S+ model (\d+)\+(\d+) tokens (\d+)ms$', l)
        if m:
            # in place a `say` step gets no model, so the replay walks this job by hand to the step and gives it the logged call
            assert cmds[-1] == 'r'; cmds.pop()
            cmds += ['p', 'x 1', 'p', 'm %s %s %s' % (m[1], m[2], m[3]), 'r']
    return cmds + ['u']
again = run(replay_cmds(first)).r(2)
jobs = first.count('\njob ') + 1
ok('a week of use (%d jobs over 7 days, %d lines) is run again from the log alone and gives the same log, line for line' % (jobs, first.count('\n') + 1),
   jobs == 12 and first == again and 'asked which circuit: Make it blue.' in first and 'by asking: Do the thing.' in first and 'by hand: ' in first)
open('build/usage-week.log', 'w').write(first + '\n')

# ------------------------------------------------------------------ the router (roadmap C.3)
reqs = [l.rstrip('\n').split('\t') for l in open('tests/router_requests.txt') if not l.startswith('#')]
assert len(reqs) == 50
res = run(['i'] + ['q ' + r[2] for r in reqs])
got = ['ask' if v == 0 else NAMES[v - 1] for v in res.vs(7)]
tot = {'A': [0, 0], 'B': [0, 0]}
wrong_guess, asked_needlessly, unclear_asked, unclear = [], [], 0, 0
for (want, part, text), g in zip(reqs, got):
    tot[part][1] += 1
    if want == 'ask':
        unclear += 1
        unclear_asked += g == 'ask'
    if g == want: tot[part][0] += 1
    elif g == 'ask': asked_needlessly.append(text)
    else: wrong_guess.append('%s (sent to %s, meant %s)' % (text, g, want))
a, b = tot['A'], tot['B']
print('router: %d of 50 requests sent to the right circuit or rightly asked back (%d %%)' % (a[0] + b[0], (a[0] + b[0]) * 2))
print('        set A, which the word lists were written against: %d of %d' % tuple(a))
print('        set B, not looked at while they were written:     %d of %d (%d %%)' % (b[0], b[1], b[0] * 100 // b[1]))
print('        asked back although a circuit was meant: %d; sent to a wrong circuit: %d' % (len(asked_needlessly), len(wrong_guess)))
for t in asked_needlessly: print('          asked: ' + t)
for t in wrong_guess: print('          wrong: ' + t)
ok('the unclear requests are asked back, not guessed (%d of %d)' % (unclear_asked, unclear), unclear_asked == unclear)
ok('the router chooses as measured when its rules were written: 25 of 25 seen, 21 of 25 unseen', a == [25, 25] and b == [21, 25])
ok('the router made no model call', run(['i', 'q why did it crash', 'G']).v(176) == 0)

# ---------------------------------------------------------------- real inputs (roadmap 5.3)
o = run(['i', 'K 1 14 %d 0' % 0x5da63a, 'B %d' % 0x5da63a, 'B %d' % 0x4dd664, 'Y %d %d' % (0x5da50c, 0x5db000), 'Y %d %d' % (0x5da50c, 0x5db000),
         'g %d' % QUACK, 'c %d %d 0 0' % (QUACK, T['repro']), 'O', 'T', 'T', 'c %d %d 0 0' % (QUACK, T['repro']), 'T'])
rep = o.r(62)
ok('with no stop in this run\'s log Quack reads the record of the run before: the exception, the place by name, the callers',
   'before this restart' in rep and 'in rpt_tick' in rep and 'null page' in rep and 'called from: rpt_tick 00000000004dd664' in rep
   and 'fix the access in rpt_tick' in rep)
ok('Quack files one report about it, once', o.r(61, 0) == 'the kernel stopped before the last restart, in rpt_tick' and o.r(61, 1) == '' and o.r(61, 2) == '')
o = run(['i', 'c %d %d 0 0' % (QUACK, T['repro']), 'g %d' % QUACK, 'K 0 0 0 0', 'c %d %d 0 0' % (QUACK, T['repro']), 'O'])
o2 = run(['i', 'g %d' % QUACK, 'K 2 5 %d 0' % 0x4dd700, 'c %d %d 0 0' % (QUACK, T['repro']), 'O'])
ok('a kernel that stopped itself is told by its reason, and an address no list knows stays an address',
   'the kernel stopped itself, reason 5' in o2.r(62) and '00000000004dd700' in o2.r(62))
o = run(['i', 'F 3 2 4', 'g %d' % WRENCH, 'c %d %d 3 0' % (WRENCH, T['svc_restart']), 'O', 'N 3', 'N 3', 'g %d' % SPARK,
         'c %d %d 3 0' % (SPARK, T['diagnose']), 'O', 'c %d %d 3 1' % (SPARK, T['modprobe']), 'N 3', 'y', 'O', 'N 3', 'g %d' % SPARK, 'c %d %d 3 0' % (SPARK, T['modprobe']), 'y', 'N 3'])
ok('a service the kernel feeds is not "restarted" by the table: the restart is asked of the kernel, once, and the state stays the kernel\'s',
   'asked the system to start service net' in o.r(62, 0) and o.vs(180)[:2] == [1, 0] and o.vs(182)[0] == 2)
ok('a driver module the kernel feeds: its state and restarts are the kernel\'s; loading it waits for a yes, and it and taking it out are then asked of the kernel',
   'driver net crashed 4 times' in o.r(62, 1) and 'asked the system to load driver net' in o.r(62, 2) and o.vs(181)[2:] == [0, 2, 1] and o.vs(4)[-2] == 1)

# ---------------------------------------------------------------- the ledger over more than one run (roadmap 5.3)
o = run(['i', 'b %d 3' % C['check'], 'r', 'H 0', 'H 2 3', 'i', 'H 1', 'b %d 3' % C['brief'], 'r', 'H 3', 'H 1'])
kept = o.v(190)
ok('the kept ledger checks as a chain; one changed entry is found at the entry after it', kept > 4 and o.vs(192) == [5, 0])
ok('a new run links its entries on to the kept head: its first entry carries the next number and its chain holds',
   o.vs(191)[0] == 1 and o.v(193) == 0 and o.v(194) == kept and o.v(195) > 0)
ok('once a run has entries the head is not replaced', o.vs(191)[1] == 0)

print('FAILED %d' % fails if fails else 'all circuit tests passed')
sys.exit(1 if fails else 0)
