#!/usr/bin/env python3
"""Work traces (apps/traces.p, roadmap E.3): what NeOS notices of its user's work when asked to, its guess at the next step
scored against two simple guesses, and what the work shows, kept as noticed lines in the memory only when asked.
In the real shell (build/neos-sim). Every check reads the conversation and the files back as text and compares the words.
The three guessers are written a second time here, in Python, and the score in the file must be the score they get.
   python3 tests/test_traces.py"""
import os, subprocess, sys, re
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
os.chdir(ROOT)
from shotlib import NEW, Sc
import shot

subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL)
S = open('apps/strings.txt').read()
def string(key):
    return re.search(r'^%s\|(.*)$' % key, S, re.M).group(1).replace('\\n', '\n')
HEAD, MEMHEAD, DAY = string('TR_HEAD'), string('EG_HEAD'), '2026-12-23'
fails = 0
def check(name, ok, why=''):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(why)), flush=True)
    if not ok: fails += 1

def files(err):
    out = {}
    for m in re.finditer(r'^X (\d+) (\d+)\n', err, re.M):
        n = int(m.group(2)); out[int(m.group(1))] = err[m.end():m.end() + n]
    return out

APPS = {'calc': 'open 7 Calculator', 'files': 'open 1 Files', 'notes': 'open 16 Notes'}
def use(steps, clock='C 930'):
    """steps: a string is said to VEGA; ('app', name) opens an app and closes it; ('edit', file) opens a file in the Editor from
    the Terminal; ('save',) saves it; ('close',) closes the window in front; ('clock', hhmm) sets the clock; ('raw', [...]) is
    simulator commands. Returns VEGA's answers, the work file, the memory file, the habits file and the exit code"""
    s = Sc().app('term').t(8)
    if clock: s.c.append(clock)
    for m in steps:
        if isinstance(m, str): s.typ('chat vega ' + m, 1).key(13, 0, 3)
        elif m[0] == 'app': s.app(m[1]).t(6).key(204, 2, 6)
        elif m[0] == 'edit': s.typ('edit ' + m[1], 1).key(13, 0, 8)
        elif m[0] == 'save': s.key(ord('s'), 4, 4)
        elif m[0] == 'close': s.key(204, 2, 6)
        elif m[0] == 'clock': s.c.append('C %d' % m[1])
        elif m[0] == 'raw': s.c += list(m[1])
    s.c += ['X %d' % i for i in range(NEW, NEW + 12)]
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + s.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    f = files(p.stderr.decode(errors='replace'))
    chat = next((v for v in f.values() if v.startswith('> ')), '')
    ans = [a.replace('\n  ', '\n').rstrip('\n') for a in re.findall(r'^< (.*(?:\n  .*)*)', chat, re.M)]
    pick = lambda head: next((v for v in f.values() if v.startswith(head)), None)
    return ans, pick(HEAD), pick(MEMHEAD), pick(string('HB_HEAD')), p.returncode

# ---- the guessers a second time. seq holds steps as their lines, and None where a task starts
def pick(seq, order):
    """the commonest step after the last `order` steps, the latest when two are as common"""
    best, at = 0, None
    cand = [k for k in range(order, len(seq)) if seq[k] is not None and seq[k - order:k] == seq[len(seq) - order:]]
    for k in cand:
        c = sum(1 for j in cand if seq[j] == seq[k])
        if c >= best: best, at = c, seq[k]
    return at
def guess(seq, order):
    for o in range(order, -1, -1):
        if o <= len(seq):
            g = pick(seq, o)
            if g is not None: return g
def score(tasks):
    """[guesses, mine, habit, mostused] for a list of tasks, each a list of steps"""
    seq, sc = [], [0, 0, 0, 0]
    for t in tasks:
        g = None
        seq.append(None)
        for step in t:
            if g:
                sc[0] += 1
                for k in range(3): sc[1 + k] += g[k] == step
            seq.append(step)
            g = [guess(seq, 2), guess(seq, 1), guess(seq, 0)]
    return sc
def scoreline(tasks): return 'guesses %d right %d habit %d mostused %d\n' % tuple(score(tasks))
def body(tasks, times):
    return ''.join('task %s%s\n' % (DAY, ' %04d' % t if t else '') + ''.join(l + '\n' for l in task) for task, t in zip(tasks, times))

a, work, mem, hab, rc = use([('app', 'calc'), ('edit', 'a.txt'), ('save',), ('close',), 'my work', 'what have you learned'])
check('off: nothing is noticed and no file is made until it is asked for', work is None and a == [string('TR_R_NOFILE')] * 2 and rc == 0, (a, work))

# one task in which the step after Calculator depends on what came before it: Files, Calculator, Notes, Calculator, ...
pattern = ['calc', 'files', 'calc', 'notes'] * 5
a, work, mem, hab, rc = use(['notice my work'] + [('app', p) for p in pattern] + ['my work'])
tasks = [[APPS[p] for p in pattern]]
sc = score(tasks)
check('steps: every app opened is a line, in order, under a task line with the day and the time; the habits stay off',
      work == HEAD + scoreline(tasks) + body(tasks, [930]) and hab is None and a[0] == string('TR_R_ON'), work)
check('guesses: the score in the file is what the three guessers get when written a second time (%d of %d, the last step alone %d, the commonest step %d)' % (sc[1], sc[0], sc[2], sc[3]),
      work is not None and scoreline(tasks) in work and sc[1] > sc[2] >= sc[3], (sc, work and work[len(HEAD):len(HEAD) + 50]))
check('guesses: "my work" says the score, both simple scores, that it is too few to judge, and the guess; nothing is opened from it',
      a[1] == '%s%d%s1%s\n%s%d%s%d%s%d%s%d.\n%s\n%sopen Calculator' % (string('TR_R_KEPT1'), len(pattern), string('TR_R_KEPT2'), string('TR_R_KEPT3'), string('TR_R_SC1'), sc[1], string('TR_R_SC2'), sc[0], string('TR_R_SC3'), sc[2], string('TR_R_SC4'), sc[3], string('TR_R_FEW'), string('TR_R_GUESS')), a[1])

# files: a file opened in an app is one step (not the app and then the file), a save is a step, the same save twice is one
a, work, mem, hab, rc = use(['notice my work', ('edit', 'a.txt'), ('save',), ('save',), ('close',), ('app', 'calc'), ('edit', 'a.txt'), ('save',), ('close',)])
tasks = [['file 5 Editor | a.txt', 'save 5 Editor | a.txt', 'open 7 Calculator', 'file 5 Editor | a.txt', 'save 5 Editor | a.txt']]
check('files: a file opened is one step with its name, a save is a step, and saving twice is one step', work == HEAD + scoreline(tasks) + body(tasks, [930]), work)
check('files: only names are kept: what was typed into the file is nowhere in the work file', work is not None and 'chat' not in work and '\nfile 5 Editor | a.txt\n' in work, work)

# tasks: a step 30 minutes or more after the last one starts a new task; the guess waiting at the break is not scored
day = [(930, ['a.txt', 'calc']), (1015, ['a.txt', 'calc']), (1400, ['a.txt', 'notes']), (1900, ['b.txt']), (10, ['a.txt', 'calc']), (40, ['a.txt'])]
steps, tasks = ['notice my work'], []
for hhmm, what in day:
    steps.append(('clock', hhmm)); tasks.append([])
    for w in what:
        if w.endswith('.txt'): steps += [('edit', w), ('close',)]; tasks[-1].append('file 5 Editor | ' + w)
        else: steps.append(('app', w)); tasks[-1].append(APPS[w])
a, work, mem, hab, rc = use(steps + ['my work', 'what have you learned', 'remember what you learned', 'memory', 'remember what you learned', 'memory'])
check('tasks: a step half an hour after the last one starts a new task, also over midnight, and the score counts only guesses inside a task',
      work == HEAD + scoreline(tasks) + body(tasks, [h for h, w in day]), work)
check('tasks: "my work" counts them', a[1].startswith('%s10%s6%s' % (string('TR_R_KEPT1'), string('TR_R_KEPT2'), string('TR_R_KEPT3'))), a[1])
lead = string('TR_P_LEAD')
p1 = string('TR_P_1') + 'open a.txt in Editor (5 of 6 tasks)'
p2 = string('TR_P_2') + 'a.txt (5 of 6 openings)'
sure = (5 + 1) * 1000 // (6 + 2)
check('learned: what holds in more than half of at least 5 is said with its count and how sure, and what does not is left out (the time of day: 2 of 6)',
      a[2] == string('TR_R_LEARN') + ''.join('\n- %s%s%d%s' % (p[:-1], string('TR_R_SURE'), sure, string('TR_R_SURE2')) for p in (p1, p2)), a[2])
check('learned: asking writes nothing into the memory; "remember what you learned" writes each as a noticed line with how sure it is',
      mem == MEMHEAD + '1 noticed %s %d | %s%s\n2 noticed %s %d | %s%s\n' % (DAY, sure, lead, p1, DAY, sure, lead, p2) and a[3] == string('TR_R_KEEP') + '1, 2.', (a[3], mem))
check('learned: every noticed line has the form the contracts read as a claim: number, noticed, date, how sure of 1000, words',
      mem is not None and all(re.fullmatch(r'\d+ noticed \d{4}-\d\d-\d\d \d{1,4} \| Noticed, not told: .+', l) for l in mem[len(MEMHEAD):].splitlines()), mem)
check('learned: "memory" lists them as noticed and not told, and keeping them a second time replaces them instead of adding',
      a[4].endswith('\n1. %s%s (%s)\n2. %s%s (%s)' % (lead, p1, DAY, lead, p2, DAY)) and a[5] == a[3] and a[6] == a[4] and mem.count('noticed') == 2, (a[4], a[6]))

a, work, mem, hab, rc = use(['notice my work', ('app', 'calc'), ('app', 'files'), 'what have you learned', 'remember what you learned'])
check('learned: with too little to go on it says so and the memory file is not made', a[1] == string('TR_R_NOLEARN') and a[2] == string('TR_R_NOLEARN') and mem is None, (a, mem))

a, work, mem, hab, rc = use(['notice my work', ('app', 'calc'), ('app', 'files'), 'stop noticing my work', ('app', 'notes'), ('edit', 'a.txt'), ('close',), 'my work', 'notice my work', ('app', 'notes'), 'my work'])
tasks = [[APPS['calc'], APPS['files']], [APPS['notes']]]
check('switch: stopped, nothing more is kept and the file says so; started again, a new task begins and the old guess is not scored',
      a[1] == string('TR_R_OFF') and a[2].startswith(string('TR_R_PAUSED')) and work == HEAD + scoreline(tasks) + body(tasks, [930, 930]), (a[1:3], work))

a, work, mem, hab, rc = use(['notice my work', ('app', 'calc'), ('app', 'files'), 'forget my work', 'my work', ('app', 'notes')])
tasks = [[APPS['notes']]]
check('forget: the steps and the score are gone and noticing goes on from nothing', a[1] == string('TR_R_WIPED') and work == HEAD + scoreline(tasks) + body(tasks, [930]), (a, work))

a, work, mem, hab, rc = use(['notice my work', 'remember that my name is Hugo', ('app', 'calc'), ('app', 'files'), 'forget everything', 'yes'])
check('forget: "forget everything" takes the work with the memory', work == HEAD + 'guesses 0 right 0 habit 0 mostused 0\n' and mem == MEMHEAD, (work, mem))

a, work, mem, hab, rc = use(['notice my work', ('app', 'calc'), ('app', 'files')], clock=None)
tasks = [[APPS['calc'], APPS['files']]]
check('clock: without one the task line has the day and no time', work == HEAD + scoreline(tasks) + body(tasks, [0]), work)

# a full file: the oldest task goes, nothing else. The file is filled by hand (the simulator's W writes bytes at its end)
old = ['task 2026-01-%02d 0900\n' % (d + 1) + ''.join('file 5 Editor | chapter-%02d-%02d.txt\n' % (d, i) for i in range(11)) for d in range(19)]
fill = ''.join(old)
a, work, mem, hab, rc = use(['notice my work', ('raw', ['W %d %d' % (NEW + 3, c) for c in fill.encode()]), ('app', 'calc'), 'my work'])
check('full: a full file drops its oldest task and keeps every later line, the new step included',
      work is not None and len(work) <= 7600 and old[0] not in work and work.endswith(''.join(old[1:]) + 'task %s 0930\n%s\n' % (DAY, APPS['calc'])) and work.startswith(HEAD + 'guesses 0 '), (len(fill), work and (len(work), work[len(HEAD):len(HEAD) + 80], work[-80:])))

# by hand: a line deleted in the Editor is forgotten, a note that is not a step is kept and not counted
note = 'my own note\n'
a, work, mem, hab, rc = use(['notice my work', ('app', 'calc'), ('raw', ['W %d %d' % (NEW + 3, c) for c in note.encode()]), ('app', 'files'), 'my work'])
check('by hand: a line that is not a step stays in the file and is not counted as one',
      work == HEAD + 'guesses 1 right 0 habit 0 mostused 0\ntask %s 0930\n%s\n%s%s\n' % (DAY, APPS['calc'], note, APPS['files']) and a[1].startswith(string('TR_R_KEPT1') + '2'), (a[1], work))

print('traces: %s' % ('all passed' if fails == 0 else '%d failed' % fails))
sys.exit(1 if fails else 0)
