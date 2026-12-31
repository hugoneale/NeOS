#!/usr/bin/env python3
"""How words.txt was made, kept so that it can be made again with more or fewer words. Not part of any build.
  mkwords.py WORDNET_DICT_DIR HOW_MANY > words.txt
WORDNET_DICT_DIR is the `dict` folder of WordNet 3.0 (Princeton University; its licence is LICENSE-WordNet.txt beside this file).
The words are the HOW_MANY single words that WordNet's tagged texts use most (index.sense counts them); of each, the sense used
most, cut to 80 letters. A line of words.txt is  word|n v a r|what it means. The lines are in the order of the words.
How many fit is a matter of room: a program holds its data as numbers in its code, which takes three times the room
(gendict.py), and all programs share the system file. 1,500 words cost about 140 KB of the program and 90 KB of that file."""
import collections, re, sys
d, N = sys.argv[1], int(sys.argv[2])
POS = {'1': 'n', '2': 'v', '3': 'a', '4': 'r', '5': 'a'}
FILE = {'n': 'noun', 'v': 'verb', 'a': 'adj', 'r': 'adv'}
senses = collections.defaultdict(list)
for l in open(d + '/index.sense'):
    key, off, num, cnt = l.split()
    lemma, rest = key.split('%')
    if not re.fullmatch(r'[a-z]{2,16}', lemma): continue
    senses[lemma].append((int(cnt), -int(num), POS[rest[0]], int(off)))
gloss, form = {}, {}
for p, f in FILE.items():
    for l in open(d + '/data.' + f):
        if l[0] == ' ': continue
        g = l.split(' | ', 1)[1].strip()
        g = re.split(r'; "|;? *"', g)[0]             # the examples in quotes are left out
        g = re.sub(r'\s+', ' ', g).strip(' ;')
        gloss[(p, int(l[:8]))] = g
        f = l.split(' | ')[0].split()
        form[(p, int(l[:8]))] = f[4:4 + 2 * int(f[3], 16):2]      # the words of the sense as they are written: Monday, not monday
def short(g, cap=80):
    g = re.sub(r'^\([^)]*\) ', '', g)              # "(usually followed by `to') having ..." starts at "having"
    if len(g) <= cap: return g
    g = g.split('; ')[0]
    if len(g) <= cap: return g
    g = g[:cap].rsplit(' ', 1)[0]
    if g.count('(') > g.count(')'): g = g[:g.rindex('(')]
    w = g.rstrip(' ,;:').split(' ')
    while w and w[-1] in ('that', 'of', 'or', 'and', 'the', 'a', 'an', 'to', 'in', 'for', 'with', 'by', 'is', 'as', 'which', 'from', 'on', 'at', 'who', 'its', 'are', 'be', 'into', 'than', 'but', 'some', 'not', 'one', 'when', 'where', 'being', 'has', 'have', 'used', 'usually', 'especially', 'between', 'about', 'any', 'this', 'other', 'your', 'their', 'his', 'very'):
        w.pop()
    return ' '.join(w).rstrip(' ,;:')
top = sorted(senses, key=lambda w: (-sum(s[0] for s in senses[w]), w))[:N]
out = []
for w in sorted(top):
    cnt, num, p, off = max(senses[w])
    g = short(gloss[(p, off)])
    w = next((x for x in form[(p, off)] if x.lower() == w), w)
    if g and all(32 <= ord(c) < 127 and c != '|' for c in g): out.append('%s|%s|%s' % (w, p, g))
print('\n'.join(out))
