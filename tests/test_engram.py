#!/usr/bin/env python3
"""Engram memory tests: what VEGA is told to remember, in the real shell (build/neos-sim), through the Terminal's `chat vega ...`.
Every test reads the conversation and the memory file back as text (the simulator's X command) and compares the words.
   python3 tests/test_engram.py            without a language model: the standard build
   AI_MODEL=model.nem python3 tests/test_engram.py     also asks the real model a question that only the memory can answer
                                                       (minutes: one token for each tick)"""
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
HEAD = string('EG_HEAD')
DAY = '2026-12-23'          # the simulator's day (sim/sim_linux.p)
# inodes: the first conversation makes Chats (NEW) and its file; the first memory makes Engram (NEW + 2) and memory.txt
CHAT, MEM = NEW + 1, NEW + 3
fails = 0

def files(err):
    """{inode: text} from the X lines on stderr"""
    out = {}
    for m in re.finditer(r'^X (\d+) (\d+)\n', err, re.M):
        n = int(m.group(2)); out[int(m.group(1))] = err[m.end():m.end() + n]
    return out

def talk(msgs, binary='build/neos-sim', wait=0, extra=()):
    """say each of msgs to VEGA; returns the answers (one for each message) and the memory file"""
    s = Sc().app('term').t(8)
    for m in msgs:
        if isinstance(m, tuple): s.c += list(m); continue
        s.typ('chat vega ' + m, 1).key(13, 0, 3)
        if wait: s.t(wait)
    s.c += ['X %d' % CHAT, 'X %d' % MEM]
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + s.c) + '\n').encode()
    p = subprocess.run([binary], input=data, capture_output=True)
    f = files(p.stderr.decode(errors='replace'))
    ans = [a.replace('\n  ', '\n').rstrip('\n') for a in re.findall(r'^< (.*(?:\n  .*)*)', f.get(CHAT, ''), re.M)]
    return ans, f.get(MEM, ''), p.returncode

def check(name, ok, why=''):
    global fails
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + str(why)))
    if not ok: fails += 1

def line(n, words, kind='told'):
    return '%d %s %s | %s\n' % (n, kind, DAY, words)

a, mem, rc = talk(['remember that my name is Hugo.', 'Remember I prefer the dark look', 'note that my cat is called Pixel', 'memory'])
check('remember: three things told are three lines with their date in a file', rc == 0 and mem == HEAD + line(1, 'my name is Hugo') + line(2, 'I prefer the dark look') + line(3, 'my cat is called Pixel'), mem)
check('remember: each is confirmed with its number and its words', a[0] == string('EG_R_KEPT') + '1: my name is Hugo' and a[1].endswith('2: I prefer the dark look'), a[:2])
check('memory: the list has every memory, its number and its date', a[3] == string('EG_R_LIST') + '\n1. my name is Hugo (%s)\n2. I prefer the dark look (%s)\n3. my cat is called Pixel (%s)' % (DAY, DAY, DAY), a[3])

a, mem, rc = talk(['remember that my name is Hugo', 'remember that MY NAME IS HUGO', 'do you remember my name?', 'remember when we met?', 'remember'])
check('remember: the same words twice are one memory', mem == HEAD + line(1, 'my name is Hugo') and a[1].startswith(string('EG_R_HAVE') + '1'), (a, mem))
check('remember: a question is not kept', mem.count('\n') == 2 and a[3] == string('CH_NOMODEL'), a)
check('remember: with nothing after it, it says how', a[4] == string('EG_R_HELP'), a[4])

a, mem, rc = talk(['remember that I prefer the dark look', 'correct 1 to I prefer the light look', 'history 1', 'which look do I prefer?', 'correct 7 to x', 'correct 1'])
check('correct: the new words are a new line and the old line stays as its history', mem == HEAD + line(1, 'I prefer the dark look', 'old') + line(1, 'I prefer the light look'), mem)
check('correct: the history shows both versions, the old one marked', a[2] == string('EG_R_HIST') + '1:\n1. I prefer the dark look (was, %s)\n1. I prefer the light look (%s)' % (DAY, DAY), a[2])
check('correct: a question gets the new answer and not the old one', a[3] == string('EG_R_FROM') + '\n- I prefer the light look', a[3])
check('correct: a number that is not there, and no new words', a[4] == string('EG_R_NOSUCH') and a[5] == string('EG_R_HELP'), a[4:])

a, mem, rc = talk(['remember that my name is Hugo', 'remember that my cat is called Pixel', 'remember that my dog is called Byte', 'correct 2 to my cat is called Voxel',
                   'forget 2', 'forget 9', 'forget the dog', 'forget called', 'memory'])
check('forget: the memory goes from the file with its older versions', mem == HEAD + line(1, 'my name is Hugo'), mem)
check('forget: by number, and it says what went', a[4] == string('EG_R_GONE') + '2: my cat is called Voxel', a[4])
check('forget: by a word, when one memory has it', a[6] == string('EG_R_GONE') + '3: my dog is called Byte', a[6])
check('forget: a number that is not there, words that fit nothing', a[5] == string('EG_R_NOSUCH') and a[7] == string('EG_R_NOMATCH'), (a[5], a[7]))

a, mem, rc = talk(['remember that my cat is called Pixel', 'remember that my dog is called Byte', 'forget called'])
check('forget: words that fit two memories forget neither and ask which', mem.count('\n') == 3 and a[2] == string('EG_R_WHICH') + '\n- 2: my dog is called Byte\n- 1: my cat is called Pixel', (a[2], mem))

a, mem, rc = talk(['remember that my name is Hugo', 'remember that I write P-Type', 'forget everything', 'hello', 'memory', 'forget everything', 'yes', 'memory', 'forget all'])
check('forget everything: asks first, and anything but yes leaves the memory alone', a[2] == string('EG_R_SURE') and a[4].count('\n') == 2, a[2:5])
check('forget everything: after yes the file is its heading and nothing else', mem == HEAD and a[6] == string('EG_R_WIPED') and a[7] == string('EG_R_NONE') and a[8] == string('EG_R_NONE'), (a[6:], mem))

a, mem, rc = talk(['remember that my name is Hugo', 'stop using memory', 'what is my name?', 'memory', 'use memory', 'what is my name?'])
check('switch: off, a question is not answered from the memory, and the file says so', a[2] == string('CH_NOMODEL') and a[3].startswith(string('EG_R_LISTOFF')), a[2:4])
check('switch: on again, it is', a[5] == string('EG_R_FROM') + '\n- my name is Hugo' and mem == HEAD + line(1, 'my name is Hugo'), (a[5], mem))

a, mem, rc = talk(['remember that I like dark themes', 'remember that my editor font is JetBrains Mono', 'remember that I live in Leeds',
                   'which theme do I like?', 'what FONT does my editor use?', 'where do I live', 'what is the weather?', 'make it look like windows xp'])
check('recall: a word of the question finds its memory, plural or capital or not', a[3].endswith('\n- I like dark themes') and a[4].endswith('\n- my editor font is JetBrains Mono') and a[5].endswith('\n- I live in Leeds'), a[3:6])
check('recall: a question that shares no word is not answered from the memory', a[6] == string('CH_NOMODEL'), a[6])
check('recall: a request to change the look is still one', a[7] == string('LK_TRY'), a[7])

a, mem, rc = talk(['remember that a | b', 'remember', 'forget'])
check('limits: a bar in the words is kept; remember and forget with nothing after them say how', mem == HEAD + line(1, 'a | b') and a[1] == string('EG_R_HELP') and a[2] == string('EG_R_HELP'), (a, mem))

# a file filled by hand to its limit (the Terminal's line is shorter than a memory may be)
fill = ''.join('%d told 2026-01-02 | %s\n' % (i + 2, 'z' * 150) for i in range(44))
w = tuple('W %d %d' % (MEM, c) for c in fill.encode())
a, mem, rc = talk(['remember that my name is Hugo', w, 'remember that this one does not fit any more', 'what is my name'])
check('limits: a full file refuses more, loses nothing and still answers', mem == HEAD + line(1, 'my name is Hugo') + fill and a[1] == string('EG_R_FULL') and a[2].endswith('- my name is Hugo'), (len(mem), a[1:]))
long = 'y' * 300
w = tuple('W %d %d' % (MEM, c) for c in ('5 told 2026-01-02 | %s\n' % long).encode())
a, mem, rc = talk(['remember that my name is Hugo', w, 'correct 5 to short', 'memory'])
check('limits: a line longer than a memory may be, written by hand, is still read and can be corrected', a[1].endswith('5 now says: short') and mem.endswith(line(5, long).replace(DAY, '2026-01-02').replace('told', 'old') + line(5, 'short')), (a, mem[-80:]))

# the file changed by hand: a line taken out is forgotten, words changed are the memory, a line that is not a memory stays and is ignored
by_hand = 'my own note, not a memory\n9 told 2026-01-02 | I was born in May\nx told | nothing\n'
w = tuple('W %d %d' % (MEM, c) for c in by_hand.encode())
a, mem, rc = talk(['remember that my name is Hugo', w, 'when was I born?', 'remember that I write P-Type', 'forget 1', 'memory'])
check('by hand: a line written in the Editor is a memory, and one that is not a memory is left as it is',
      a[1].endswith('- I was born in May') and mem == HEAD + by_hand + line(10, 'I write P-Type') and a[4].endswith('9. I was born in May (2026-01-02)\n10. I write P-Type (%s)' % DAY), (a[1:], mem))

a, mem, rc = talk(['what do you know about me?', 'forget everything', 'history 3', 'forget 1'])
check('empty: nothing kept, nothing breaks, and no file is made by asking', a[0] == string('EG_R_NONE') and a[1] == string('EG_R_NONE') and mem == '' and rc == 0, (a, mem))

# ---- habits (apps/habits.p): off until asked for; then every app opened is a guess checked and a count learned
def use(msgs_and_apps, clock='C 930'):
    """strings are said to VEGA, tuples are apps opened and closed again (Alt+F4); returns answers, habits file, memory file"""
    s = Sc().app('term').t(8)
    if clock: s.c.append(clock)
    for m in msgs_and_apps:
        if isinstance(m, tuple):
            for a in m: s.app(a).t(6).key(204, 2, 6)
        else: s.typ('chat vega ' + m, 1).key(13, 0, 3)
    s.c += ['X %d' % i for i in range(NEW, NEW + 5)]
    data = open('build/assets.bin', 'rb').read() + ('\n'.join(shot.login() + s.c) + '\n').encode()
    p = subprocess.run(['build/neos-sim'], input=data, capture_output=True)
    f = files(p.stderr.decode(errors='replace'))
    chat = next((v for v in f.values() if v.startswith('> ')), '')
    ans = [a.replace('\n  ', '\n').rstrip('\n') for a in re.findall(r'^< (.*(?:\n  .*)*)', chat, re.M)]
    hab = next((v for v in f.values() if v.startswith(string('HB_HEAD'))), None)
    mem = next((v for v in f.values() if v.startswith(HEAD)), None)
    return ans, hab, mem, p.returncode
HB = string('HB_HEAD')

a, hab, mem, rc = use([('calc', 'files', 'calc', 'files'), 'habits'])
check('habits: nothing is noticed, and no file is made, until it is asked for', hab is None and a[0] == string('HB_R_NOFILE') and rc == 0, (a, hab))

a, hab, mem, rc = use(['notice my habits', ('calc', 'files') * 5 + ('notes',), 'habits'])
want = HB + 'guesses 10 right 7 mostused 0\nafter 0 signing in > 7 Calculator : 1\nafter 1 Files > 7 Calculator : 4\nafter 1 Files > 16 Notes : 1\nafter 7 Calculator > 1 Files : 5\n' \
          'time 1 morning > 1 Files : 5\ntime 1 morning > 7 Calculator : 5\ntime 1 morning > 16 Notes : 1\n'
check('habits: the file holds which app followed which, the time of day, the counts and the score, and nothing else', hab == want, hab)
check('habits: the loop guesses, is checked by what is opened next, and learns: 7 of 10 right once the pattern is seen twice',
      a[1] == string('HB_R_SC1') + '7' + string('HB_R_SC2') + '10' + string('HB_R_SC3') + '0.\nAfter Calculator you open Files (5 times)\nAfter Files you open Calculator (4 times)\n' + string('HB_R_GUESS') + 'Files', a[1])

a, hab, mem, rc = use(['notice my habits', ('calc', 'files'), 'stop noticing', ('calc', 'files', 'calc', 'files'), 'habits', 'notice my habits', ('notes',), 'habits'])
check('habits: stopped, nothing more is counted and the file says so; started again, it goes on', a[2].startswith(string('HB_R_PAUSED')) and 'after 7 Calculator > 1 Files : 1\n' in hab and 'after 0 signing in > 16 Notes : 1' in hab and hab.startswith(HB + 'guesses 1 right 0') and '!off' not in hab, (a[2], hab))

a, hab, mem, rc = use(['notice my habits', ('calc', 'files', 'calc', 'files'), 'forget habits', 'habits', ('notes',)])
check('habits: forgotten, the counts and the score are gone and noticing goes on from nothing', a[1] == string('HB_R_WIPED') and hab == HB + 'guesses 0 right 0 mostused 0\nafter 1 Files > 16 Notes : 1\ntime 1 morning > 16 Notes : 1\n', (a, hab))

a, hab, mem, rc = use(['notice my habits', 'remember that my name is Hugo', ('calc', 'files'), 'forget everything', 'yes'])
check('habits: "forget everything" takes the habits with the memory', hab == HB + 'guesses 0 right 0 mostused 0\n' and mem == HEAD, (hab, mem))

a, hab, mem, rc = use(['notice my habits', ('calc', 'files', 'calc')], clock=None)
check('habits: without a clock no time of day is written', '\ntime ' not in hab and 'after 7 Calculator > 1 Files : 1' in hab, hab)

model = os.environ.get('AI_MODEL')
if model:
    # the simulator reads the model from /tmp/neos.nem
    if os.path.realpath(model) != os.path.realpath('/tmp/neos.nem'):
        if os.path.lexists('/tmp/neos.nem'): os.remove('/tmp/neos.nem')
        os.symlink(os.path.abspath(model), '/tmp/neos.nem')
    subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL, env=dict(os.environ, AI_MODEL=model))
    os.replace('build/neos-sim', 'build/neos-sim-ai')
    subprocess.run(['tools/build_sim.sh'], check=True, stdout=subprocess.DEVNULL, env={k: v for k, v in os.environ.items() if k != 'AI_MODEL'})
    a, mem, rc = talk(['remember that my name is Hugo', 'remember that my cat is called Pixel', 'What is my cat called?'], binary='build/neos-sim-ai', wait=70)
    print('     the model said: ' + (a[-1] if a else ''))
    check('model: the real model answers a question from what it was told', len(a) == 3 and 'Pixel' in a[-1], a)
    a, mem, rc = talk(['remember that my cat is called Pixel', 'stop using memory', 'What is my cat called?'], binary='build/neos-sim-ai', wait=70)
    print('     the model said: ' + (a[-1] if a else ''))
    check('model: with the memory switched off the model is not given it', len(a) == 3 and 'Pixel' not in a[-1], a)

print('engram: %s' % ('all passed' if fails == 0 else '%d failed' % fails))
sys.exit(1 if fails else 0)
