#!/usr/bin/env python3
"""The fields of a page's forms (apps/webfld.p), in the browser's window as NeOS runs it (build/prog/browser.bin) with this file in the place
of the desktop and the network (tests/neos_run.py): the same form on a page without scripts and on one with scripts that write down what
they hear. Seconds, no virtual machine.  test_forms.py [--built]: --built takes build/prog/browser.bin as it is"""
import os, random, subprocess, sys
from urllib.parse import parse_qsl
os.chdir(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); sys.path.insert(0, 'tests')
from neos_run import Program, Net, Died
if '--built' not in sys.argv: subprocess.run(['tools/build_progs.sh' if os.path.exists('build/looktexts.txt') else 'tools/build-os.sh'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
fails = []
def check(ok, what): print('PASS' if ok else 'FAIL', what); fails.append(what) if not ok else None
FORM = '''<!doctype html><title>F</title><style>.g{border:1px solid #dadce0;padding:10px 20px;width:400px;font-size:16px}.b{background:#1a73e8;color:#fff;border:none;padding:10px 24px}</style>
<form action=/s method=post><p><input name=q class=g placeholder="Search the web"> <button class=b>Look</button></p>
<p><label>Name <input name=n value="Ada"></label> <input type=password name=p value=secret> <input type=number name=k value=5 step=2 min=1 max=9></p>
<p><select name=c><option value=1>One<option value=2 selected>Two<optgroup label=More><option>Three<option disabled>Four<option>Five</optgroup></select>
<select name=m multiple size=3><option>Red<option selected>Green<option>Blue</select> <input type=range name=r min=0 max=10 value=3> <progress value=.4></progress> <input type=color value=#ff8800 name=col></p>
<p><textarea name=t rows=4 cols=40>First line
second line that is much longer than the field is wide, so it goes on in another</textarea></p>
<p><input type=checkbox name=x id=x> <label for=x>Agree</label> <input type=radio name=y value=1>a <input type=radio name=y value=2 checked>b <input type=file> <input type=submit> <input type=reset> <input disabled value=off name=off></p></form>'''
SCRIPT = '''<script>for(const k of['input','change'])addEventListener(k,e=>console.log(k,e.target.name,e.target.value.length));document.forms[0].onsubmit=e=>{e.preventDefault();console.log('SENT '+new URLSearchParams(new FormData(e.target)))}</script>'''
sent = []
def serve(m, url, h, body):
    if m == 'POST': sent.append(body.decode())
    p = {'/f': FORM, '/js': FORM + SCRIPT}.get(url[14:], 'done')
    return 200, [('Content-Type', 'text/html')], p.encode()
p = Program('browser', w=900, h=800); net = Net(p, serve); p.tick(3)
def go(u): p.key(ord('l'), 4); p.type('a.test' + u); p.key(13); p.tick(30)
def at(word, dx=3, dy=3):
    """a press on a word of the page"""
    x, y = [(x, y) for x, y, s in p.texts() if s.startswith(word) and y > 130][0]; p.click(1, x + dx, y + dy); p.tick(2)
def lines(): return [s for x, y, s in p.texts() if x == 12 and y > 315]
WANT = [('q', 'cats &dogs'), ('n', 'AXcats &dogsda'), ('p', 'secret!'), ('k', '7'), ('c', 'Five'), ('m', 'Green'), ('m', 'Blue'), ('r', '10'), ('col', '#ff8800'),
        ('t', 'First line\n>secZ\nond line that is much longer than the <field is wide, so it goes on in another'), ('x', 'on'), ('y', '2')]
def fill():
    """the same things done to either page"""
    at('Search the'); check('Search the web' in p.words(), 'the words that say what a field is for stay until something is typed')
    p.type('cats & dogs'); [p.key(200) for _ in range(4)]; p.key(8); p.type('d'); p.key(127)
    p.key(97, 4); p.key(99, 4); check(p.clip == b'cats &dogs' and p.boxes(0xb3d4fc), 'the arrows, Backspace, Delete, Ctrl+A and Ctrl+C (%s)' % p.clip)
    at('Ada', 8 + 2); p.type('Xzz'); p.key(200, 8); p.key(200, 8); p.key(118, 4)
    check('AXcats &dogsda' in p.words(), 'a press puts the caret where it is, Shift with the arrows selects, Ctrl+V puts it in its place')
    p.key(9); p.key(214); p.type('!'); check('\x80' * 7 in p.words() and 'secret' not in p.words(), 'a password is shown as dots')
    p.key(9); p.key(202); p.key(202); p.key(202); p.key(203); check(' 7 ' in p.words(), 'a number goes up and down by its steps, and not past its ends')
    at('second', 8 * 3 + 1); p.type('Z'); p.key(13); p.key(202); p.key(208); p.type('>'); p.key(203); p.key(214); p.type('<')
    check(lines()[1:] == ['>secZ', 'ond line that is much longer than the ', '<field is wide, so it goes on in another'], 'a text of many lines: broken by hand, up, down, to the start and the end (%s)' % lines()[1:])
    at('Two'); check('Three' in p.words() and 'More' in p.words(), 'a press opens a list'); p.key(27); check('Three' not in p.words(), 'Esc closes it')
    p.key(32); at('Four'); check('Three' in p.words(), 'a row that is switched off cannot be chosen'); at('Five'); check('Three' not in p.words() and 'Five' in p.words(), 'one that is not can')
    p.key(ord('o')); check('One' in p.words(), 'a letter goes to the row that begins with it'); p.key(202); p.key(203); p.key(203); check('Three' in p.words(), 'so do the arrows'); p.key(13); p.key(203); p.key(13); check('Five' in p.words(), 'and Enter takes one from the open list')
    at('Blue'); at('Agree'); x, y, w, h = p.boxes(0xd3d7de)[0]; p.click(1, x + w - 4, y + 2); p.tick(2)
    check(max(p.boxes(0x0b57d0), key=lambda b: b[2] if b[3] == 4 else 0)[2] > 115, 'a slider goes where it is pressed')
try:
    go('/f'); fill(); at('Submit'); p.tick(5); v = [(a, b.replace('\r\n', '\n')) for a, b in parse_qsl(sent[-1])] if sent else []
    check(v == WANT, 'the form sends what the fields hold, and not the one that is switched off (%s)' % v)
    go('/f'); p.key(9); p.type('x'); p.key(9); p.key(9); check(p.boxes(0xb3d4fc), 'Tab goes from field to field, and what stands in one is selected'); p.type('Bob'); check('Bob' in p.words() and 'Ada' not in p.words(), 'so that typing writes over it')
    at('Reset'); check('Ada' in p.words() and 'Search the web' in p.words(), 'the button that takes it all back')
    at('Two'); p.tick(2); a = p.words(); p.send(2, 213, 1 << 8); check(p.words().count('Search') == a.count('Search'), 'the wheel moves an open list, not the page')
    p.key(27); at('Search the'); p.type('hi'); p.key(13); p.tick(5); check(dict(parse_qsl(sent[-1])).get('q') == 'hi', 'Enter in a field of one line sends the form')
    go('/js'); fill(); at('Submit'); p.tick(5); c = p.console().split('\n'); v = parse_qsl(next((l for l in c if 'SENT' in l), '')[6:])
    check([(a, b) for a, b in v] == WANT, 'on a page with scripts they are told the same (%s)' % v)
    check(sum('change c' in l for l in c) == sum('input c' in l for l in c) > 2 and any('change x' in l for l in c) and any('change r' in l for l in c) and any('input t' in l for l in c), 'and hear of each change once')
    # any keys and presses at all
    r = random.Random(7)
    for page in ('/f', '/js'):
        go(page); p.key(9)
        for i in range(1500):
            k = r.randrange(12)
            if k == 0: p.click(1, r.randrange(900), r.randrange(130, 560))
            elif k < 7: p.key(r.choice((8, 9, 10, 27, 32, 127, 200, 201, 202, 203, 208, 214, 210, 211)), r.choice((0, 0, 8)))
            elif k < 8: p.key(r.choice(b'acvx'), 4)
            else: p.key(r.randrange(33, 127))
            if i % 50 == 0: p.tick(3)
            if i % 300 == 0: go(page); p.key(9)
    check(True, '3000 keys and presses, whatever they are, and the browser goes on running')
except Died as e: check(False, 'the browser goes on running: %s' % e)
print('%d failed' % len(fails) if fails else 'all passed'); sys.exit(1 if fails else 0)
