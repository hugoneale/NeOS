#!/usr/bin/env python3
"""Window management as Windows 11 has it, checked in the simulator: resizing from every edge, snap zones and layouts, Snap
Assist and groups, the keys, Alt+Tab, Task View and virtual desktops. Run: tests/test_windows.py (builds the simulator).
  tests/test_windows.py OUT_DIR   also writes a picture of each overlay there"""
import os, subprocess, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
sys.path.insert(0, 'tools')
import shot
if subprocess.run(['sh', 'tools/build_sim.sh'], capture_output=True).returncode:
    sys.exit('the simulator did not build')
data = open('build/assets.bin', 'rb').read()
fails = 0
SUPER, ALT, CTRL, SHIFT = 1, 2, 4, 8
LEFT, RIGHT, UP, DOWN = 200, 201, 202, 203
ENTER, ESC, TAB, HOME, ALTUP = 13, 27, 9, 208, 254
def T(n=3): return ['T'] * n + ['R']
def click(x, y): return [f'M {x} {y}', f'D {x} {y}', 'R', f'U {x} {y}'] + T()
def key(c, m=0): return [f'K {c} {m}'] + T()
def drag(x0, y0, x1, y1):
    return [f'M {x0} {y0}', f'D {x0} {y0}', 'T'] + [f'M {x0 + (x1 - x0) * i // 8} {y0 + (y1 - y0) * i // 8}' for i in range(1, 9)] + ['T', 'R', f'U {x1} {y1}'] + T(14)
def hover(x, y, ticks=24): return [f'M {x} {y}', 'R'] + T(ticks)
def E(what, ident, value): return [f'E {what} {ident} {value}']
def mode(w, v): return E(1, w, v)
def rect(w, x, y, wd, h): return E(2, w, x) + E(3, w, y) + E(4, w, wd) + E(5, w, h)
def focus(w): return E(8, 0, w)
def used(w, v): return E(6, w, v)
def minimised(w, v): return E(7, w, v)
def over(v): return E(21, 0, v)
NONE, FLY, ASSIST, ALTTAB, STICKY, TASK, MENU, PEEK, MOVE = range(9)
def case(name, steps, place=True):
    global fails
    lines = shot.login() + ['R'] + (PLACE if place else []) + steps
    why = ''
    try:
        p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(lines) + '\n').encode(), capture_output=True, timeout=60)
        ok = p.returncode == 0
        if not ok:
            why = '  exit %d, lines %s' % (p.returncode, ' '.join('%r' % lines[int(l[1:]) - 1] for l in p.stderr.decode().split() if l[0] == 'F'))
    except subprocess.TimeoutExpired:
        ok, why = False, '  did not end'
    print(('PASS ' if ok else 'FAIL ') + name + why, flush=True)
    fails += not ok

# after signing in Getting Started (window 1), 640 by 400, greets from the middle of the work area (y 66..1008): at 640,337. Every
# case below first takes it by its title bar to 120,70, so the cases say where things are and not where Getting Started opens
PLACE = drag(820, 355, 300, 88)
start = rect(1, 120, 70, 640, 400)
case('Getting Started opens in the middle of the work area', rect(1, 640, 337, 640, 400), place=False)
two = key(116, SUPER) + T(10) + key(TAB, ALT) + key(ALTUP) + focus(1)          # a terminal (2), Getting Started in front again

case('the left edge resizes and the right side stays', start + drag(120, 300, 20, 300) + rect(1, 20, 70, 740, 400))
case('the right edge resizes', drag(758, 300, 858, 300) + rect(1, 120, 70, 740, 400))
case('the lower edge resizes', drag(400, 468, 400, 528) + rect(1, 120, 70, 640, 460))
case('the top edge resizes', drag(400, 71, 400, 171) + rect(1, 120, 170, 640, 300))
case('a corner resizes both ways', drag(122, 468, 222, 568) + rect(1, 220, 70, 540, 500))
case('the edges reach a little outside the window', drag(764, 300, 864, 300) + E(4, 1, 740))
# Getting Started grows taller when it is made narrow, so that its words stay inside (lt_fit in shell/latui.p)
case('a window stops at its smallest size', drag(758, 300, 0, 300) + E(2, 1, 120) + E(3, 1, 70) + E(4, 1, 260))
case('the buttons at the end of the tabs work while the window fills the screen', click(984, 1036) + T(10) + used(2, 1) + key(UP, SUPER) + mode(2, 1) + click(1851, 88) + mode(2, 0) + key(UP, SUPER) + click(1897, 88) + T(20) + used(2, 0))
case('double click on the top edge: as tall as the screen, and back', click(400, 71) + click(400, 71) + mode(1, 11) + rect(1, 120, 66, 640, 942) + ['T'] * 20 + click(400, 68) + click(400, 68) + mode(1, 0) + rect(1, 120, 70, 640, 400))
case('the lower edge dragged to the taskbar makes it as tall as the screen', drag(400, 468, 400, 1030) + mode(1, 11))
case('Super+Shift+Up and Down: as tall as the screen', key(UP, SUPER | SHIFT) + mode(1, 11) + key(DOWN, SUPER | SHIFT) + mode(1, 0))

# full screen: the title is in the top bar, so the 44 lines of the window's own title lie under that bar and its content begins right below
case('filling the screen leaves no empty strip under the top bar', key(UP, SUPER) + mode(1, 1) + rect(1, 0, 22, 1920, 986) + key(DOWN, SUPER) + mode(1, 0) + start)
case('twice on the free part of the top bar gives a full window its size back', key(UP, SUPER) + mode(1, 1) + ['T'] * 20 + click(1100, 34) + click(1100, 34) + mode(1, 0) + start)
case('a full window is pulled down by the free part of the top bar', key(UP, SUPER) + mode(1, 1) + ['T'] * 20 + drag(1100, 34, 1100, 400) + mode(1, 0) + rect(1, 780, 382, 640, 400))
case('one press there changes nothing, nor two when no window is full', key(UP, SUPER) + ['T'] * 20 + click(1100, 34) + mode(1, 1) + key(DOWN, SUPER) + ['T'] * 20 + click(1100, 34) + click(1100, 34) + mode(1, 0) + start)

case('drag to the left edge: half', drag(300, 88, 1, 500) + mode(1, 2) + rect(1, 0, 66, 960, 942))
case('drag to a corner: a quarter', drag(300, 88, 1919, 900) + mode(1, 7) + rect(1, 960, 537, 960, 471))
case('drag to the top: maximise', drag(300, 88, 100, 10) + mode(1, 1))
case('dragging a snapped window away gives its size back', drag(300, 88, 1, 500) + ['T'] * 20 + drag(400, 88, 700, 300) + mode(1, 0) + E(4, 1, 640) + E(5, 1, 400))
case('the layouts bar shows at the top; a drop in a third goes there', ['M 300 88', 'D 300 88', 'T', 'M 700 100', 'M 960 96', 'R', 'M 905 100', 'R', 'U 905 100'] + T(10) + mode(1, 10) + rect(1, 640, 66, 640, 942))

# the flyout: 344 wide under the maximise button at 691,92; three layouts a row, the third is three columns
open_fly = hover(691, 92)
third_mid = click(801, 150)
case('resting on the maximise button opens the snap layouts', open_fly + over(FLY))
case('moving away closes them', open_fly + hover(100, 900, 2) + over(NONE))
case('a click on a zone snaps there', open_fly + third_mid + mode(1, 10) + rect(1, 640, 66, 640, 942) + over(NONE))
case('Super+Z, then the number of a layout and of a zone', key(122, SUPER) + over(FLY) + key(ord('3')) + key(ord('1')) + mode(1, 10) + rect(1, 0, 66, 640, 942))
case('Escape closes the layouts', key(122, SUPER) + key(ESC) + over(NONE) + mode(1, 0))

case('Super+Left offers the other window for the other half', two + key(LEFT, SUPER) + mode(1, 2) + over(ASSIST) + key(ENTER) + mode(2, 3) + over(NONE) + E(23, 1, 2) + E(23, 2, 2))
case('Escape turns Snap Assist down', two + key(LEFT, SUPER) + key(ESC) + over(NONE) + mode(2, 0))
case('the border between two snapped windows moves both', two + key(LEFT, SUPER) + key(ENTER) + T(20) + drag(958, 500, 1098, 500) + rect(1, 0, 66, 1100, 942) + rect(2, 1100, 66, 820, 942))
case('a screen of quarters fills one by one', two + drag(300, 88, 1, 70) + mode(1, 4) + over(ASSIST) + key(ENTER) + mode(2, 5))

case('Alt+Tab goes back to the window used before', two + key(TAB, ALT) + over(ALTTAB) + key(ALTUP) + focus(2) + over(NONE))
case('Escape leaves Alt+Tab where it was', two + key(TAB, ALT) + key(ESC) + over(NONE) + focus(1))
case('Ctrl+Alt+Tab stays open until Enter', two + key(TAB, ALT | CTRL) + key(ALTUP) + over(STICKY) + key(ENTER) + focus(2) + over(NONE))
case('Alt+Esc brings the window at the back forward', two + key(ESC, ALT) + focus(2))
case('Alt+Tab offers a snap group', two + key(LEFT, SUPER) + key(ENTER) + key(TAB, ALT) + key(TAB, ALT) + key(ALTUP) + mode(1, 2) + mode(2, 3))

case('Win+Down minimises, Win+Up brings it back', two + key(DOWN, SUPER) + minimised(1, 1) + key(UP, SUPER) + minimised(1, 0) + focus(1))
case('Win+D shows the desktop and then the windows again', two + key(ord('d'), SUPER) + minimised(1, 1) + minimised(2, 1) + key(ord('d'), SUPER) + minimised(1, 0) + minimised(2, 0) + focus(1))
case('Win+M minimises all, Win+Shift+M brings them back', two + key(ord('m'), SUPER) + minimised(1, 1) + minimised(2, 1) + key(ord('M'), SUPER | SHIFT) + minimised(1, 0) + minimised(2, 0))
case('Win+Home leaves only the window in front', two + key(HOME, SUPER) + minimised(1, 0) + minimised(2, 1) + key(HOME, SUPER) + minimised(2, 0) + focus(1))
case('Ctrl+Left snaps too', key(LEFT, CTRL) + mode(1, 2))
case('Ctrl+Up maximises', key(UP, CTRL) + mode(1, 1))
case('while typing, Ctrl+Left stays with the text', key(116, SUPER) + T(10) + key(LEFT, CTRL) + mode(2, 0))

case('Win+Tab opens Task View, Escape closes it', two + key(TAB, SUPER) + over(TASK) + key(ESC) + over(NONE))
case('Win+Ctrl+D adds a desktop and goes to it', two + key(ord('d'), SUPER | CTRL) + E(22, 1, 5) + E(22, 0, 4) + minimised(1, 2))
case('Win+Ctrl+Left and Right go from desktop to desktop', two + key(RIGHT, SUPER | CTRL) + E(22, 0, 1) + key(LEFT, SUPER | CTRL) + E(22, 0, 0) + minimised(1, 0))
case('Win+Ctrl+F4 closes a desktop and keeps its windows', two + key(RIGHT, SUPER | CTRL) + key(116, SUPER) + T(10) + key(204, SUPER | CTRL) + E(22, 1, 3) + E(22, 0, 0) + minimised(3, 0))

case('Alt+Space opens the menu of the window; Minimise', key(32, ALT) + over(MENU) + key(DOWN) + key(DOWN) + key(DOWN) + key(DOWN) + over(MENU) + key(ESC) + over(NONE))
case('the right button on a title bar opens the menu', ['X 300 88'] + T() + over(MENU) + click(1500, 700) + over(NONE))
case('Move from the menu: arrows move, Enter keeps', key(32, ALT) + key(DOWN) + key(ENTER) + over(MOVE) + key(RIGHT) + key(DOWN) + key(ENTER) + over(NONE) + E(2, 1, 140) + E(3, 1, 90))
# the pinned Terminal on the taskbar is at 1093,1045
case('resting on a taskbar icon shows its windows', two + hover(1093, 1045) + over(PEEK) + hover(1500, 500, 2) + over(NONE))
case('nothing to show over an app that is not open', two + hover(985, 1045) + over(NONE))
# the Editor (window 2): type two words, then Ctrl+Left goes back one word and what is typed lands before it
typed = key(ord('a')) + key(ord('b')) + key(32) + key(ord('c')) + key(ord('d'))
case('in the Editor Ctrl+Left moves by word and does not snap', click(1147, 1045) + T(30) + typed + key(LEFT, CTRL) + mode(2, 0))
# the Terminals share the right half: with thirteen each is too low for one line of text. Such a window draws none and goes on; before,
# the count of its lines went below 0, the loop over them never ended, and it stayed on "Opening..." with a processor busy
case('thirteen Terminals side by side all draw', (key(ord('t'), SUPER) + T(14)) * 13 + T(40))
# all 15 places taken (WMAXW, shell/wm.p): what is asked for next does not open, and the user is told so, by the drawer and by the Terminal
def look(name, steps, test):
    """steps, then the controls on the screen (their numbers) and the last picture to test()"""
    global fails
    p = subprocess.run(['build/neos-sim'], input=data + ('\n'.join(shot.login() + ['R'] + steps + ['R', 'S', 'L']) + '\n').encode(), capture_output=True)
    rows = p.stderr.decode().split('\n')
    bad = [l for l in rows if l[:1] == 'F']
    pic = p.stdout[-1920 * 1080 * 3:]
    ok = p.returncode == 0 and not bad and test({int(l.split()[0]) for l in rows if len(l) == 25}, pic)
    fails += not ok
    print(('PASS ' if ok else 'FAIL ') + name + ('' if ok else '  ' + ' '.join(bad)), flush=True)
def start(name): return key(255) + T(14) + [f'K {ord(c)} 0' for c in name] + ['T', 'R'] + key(ENTER) + T(20)
def words(pic, x0, x1, y0, y1):
    """is anything bright on the Terminal's dark page there"""
    return any(min(pic[(y * 1920 + x) * 3:(y * 1920 + x) * 3 + 3]) > 70 for y in range(y0, y1) for x in range(x0, x1))
NOTICE = 330            # UX_FULL, shell/notes.p
full = [l for n in ('sticky', 'reminders', 'contacts', 'dictionary', 'clock', 'calculator', 'calendar', 'notes', 'editor', 'paint', 'disk util',
                    'task man', 'studio', 'terminal') for l in start(n)] + [l for w in range(1, 16) for l in used(w, 1)]
opened = [f'K {ord(c)} 0' for c in 'open audio'] + key(ENTER) + T(10)
look('with room for one more the app opens and nothing is said', full + key(204, ALT) + T(30) + used(15, 0) + start('audio') + used(15, 1), lambda k, p: NOTICE not in k)
look('with every place taken the drawer says that the app did not open', full + start('audio'), lambda k, p: NOTICE in k)
look('the notice goes by itself after six seconds', full + start('audio') + T(200), lambda k, p: NOTICE not in k)
look('a click takes the notice away', full + start('audio') + click(960, 960), lambda k, p: NOTICE not in k)
look('the Terminal says that too many windows are open, not that it opened the app', full + opened, lambda k, p: NOTICE in k and words(p, 900, 1140, 644, 664))
print('windows: all passed' if not fails else 'windows: %d failed' % fails)
sys.exit(fails > 0)
