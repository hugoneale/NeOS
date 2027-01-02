# Lattice: how NeOS lays out what it draws

A screen says what it holds and what matters most. Lattice works out where everything stands, at any size, and moves it there. Whatever
is laid out this way can be edited by the person who uses it, and cannot end up overlapping, cut off or too small to press.

| Part | File | Test |
|---|---|---|
| The solver | `shell/lattice.p` (model: `tests/model/lattice.py`) | `tests/test_lattice.py` |
| The motion between two layouts | `shell/latmove.p` (`tests/model/motion.py`) | `tests/test_lattice.py` |
| Changes made by hand | `shell/latedit.p`, `shell/latui.p` | `tests/test_lattice.py`, `tests/test_edit_layout.py` |
| Writing that reads on glass | `shell/ground.p` | `tests/test_ground.py` |
| In the desktop | `shell/latui.p`; `start_app` in `shell/welcome.p` is the shortest example | `tests/test_edit_layout.py` |

## Saying what a screen holds

```
el_begin(0, 32)                       ; density, least size of what can be pressed
r = el_open(EK_COL, 1)                ; a column; 1 is its key, which never changes
el_pad(r, 6, 4, 5)                    ; steps of the scale: left and right, top and bottom, between
  t = lt_text(3, F_H2, T_GS0 | CT_T, th_ink())
  m = el_box(4, least, likes, height)
  el(m, EC_RANK, 1)                   ; the first to go when there is no room
el_close()
lt_solve(LS_WIN + A_START, x, y, w, h)
```

Kinds: `EK_ROW`, `EK_COL`, `EK_GRID`, `EK_BOX`, `EK_TEXT`. A width is never a number of the screen: an element says its least and what
it likes. Distances are never pixels: they are steps of 4 8 12 16 20 24 32 48, so nothing off the scale can be written.

## The solver

Four passes over one flat list, each element once in each: least and liked widths upwards, widths downwards, heights upwards (words
break by then), places downwards. No pass runs twice, so the time grows with the number of elements and with nothing else: 241 elements
take 22 to 44 microseconds on the machine that builds NeOS.

**Break points come from the content.** A row is drawn in the first form that fits: as meant; one step tighter; with short words;
without what has rank 7, then 6, down to 1; standing up as a column. A grid picks how many stand side by side. A form comes back only
when there are 8 pixels more than it needs, so a window dragged to and fro over a break point does not flicker.

**Anchors** (`el_anchor`, `el_float`): a menu, tip or flyout hangs on an element, on the side asked for, else the opposite one, else
where there is most room; it slides to stay on the screen and keeps its side while it is open.

## The motion

Every element is drawn at `new + (old - new) * d(t)` with one `d` for the whole surface and direction. What is true of both layouts (inside its
container, left of its neighbour, wide enough) is then true of every picture between them, so a change is safe while it happens, also when
it is interrupted by another. What stood side by side and now stands one above the other goes one direction first, then the other; where
two pairs disagree the old picture fades into the new one. What leaves is gone in 60 ms, what comes waits for its room. Under Reduce
motion the new layout is simply there.

## Edit layout

Press the pencil beside the mark at the top left, or right-click the desktop, the top bar, the dock, a title bar or the Getting Started window, then
Edit layout. **Change this**, at the end of every menu of the right button, opens the same editor with what was pointed at chosen and its line ready.
What is laid out is outlined. Drag a part to move it, drag its right edge to resize it; press a bare place of a bar, a window, a menu, or a button,
to choose the whole of it. The editor is `shell/edit.p`; what is pressed and dragged on the desktop itself is `shell/latui.p`.

| Part of the editor | What it does |
|---|---|
| The bar of tools | Undo, Redo, Put back; Move, Size, Room, Hide; Colour, Shape, See-through, Text, Shadow; Bars; the line; Done. A tool that the chosen thing cannot use is dimmed and its tip says why |
| The card beside what is chosen | the choices for it, one group for each kind of change, each with the value it stands at. On a low screen only the group in use is open |
| Only this, All windows (bars, menus, buttons), Everything | who a change is for |
| The foot of the card | how well writing reads on it now, as a ratio |
| "Say it" | a wish in words: `dark blue and round`, `hide it`, `make the dock green`, `undo`. The words are those of `apps/lookwords.txt` and `EY_WORDS`: no language model, nothing is sent |

Keys: arrows move a part, Delete hides it, Ctrl+Z and Ctrl+Y undo and do again, Tab goes from tool to tool, Escape empties the line and then closes.

An edit is a record beside the screen (surface, key, what, how much; `shell/latedit.p`), laid over the list before it is solved. So it is solved
like everything else, and Put back is always exact: it is for the chosen thing, or for everything when nothing is chosen. 256 steps can be undone. What is
changed by one press or one sentence is one step, also when it is the whole look (`le_hold`, `LP_LOOK`). `EF_LOCK` marks what no edit may touch:
whatever asks for consent, and the editor itself.

The records are kept as text, `layout.txt` beside `tiles.txt`, four numbers a line. NeOS looks at it once a second, so a change written by
another hand shows at once. Anything in it that no hand could have done is passed over.

### Colour, shape and shadow

These are records too. A thing is looked up under its own surface and key, then under its kind (`LS_KIND` 206: 1 bars, 2 windows, 3 menus,
4 buttons), and then it is as it ships (`sty_get`, `shell/style.p`).

| Kind of change | Number | Values |
|---|---|---|
| `LP_FILL` | 7 | the colour + 1 |
| `LP_FORM` | 8 | the corner in px + 1; 256 is a pill |
| `LP_CLEAR` | 9 | how see-through, percent + 1. A sheet is never clearer than its writing can bear over what is behind it (`sty_a`) |
| `LP_DEEP` | 10 | 1 no shadow, 2 soft, 3 deep |
| `LP_SIZE` | 11 | buttons: 1 small, 2 medium, 3 large |
| `LP_SHOW` | 12 | buttons: 1 icon, 2 word, 3 both |

Windows are `LS_APPW` 207 with the app's number, buttons `LS_BTN` 2000 + the app, menus the surfaces of their entries with the key `KEY_ALL`.

Whoever draws a sheet says whose it is: `sty_on(surface, key, kind)` before and `sty_off()` after. In between, the colours of the interface
(`lk`, `th_ink`, `st_dark` and what is built on them) are those of a sheet grown from the chosen colour (`sty_grow`): a light one keeps a tint of it
and the full colour goes to what is pressed, a dark one is a dark shade of it, and the writing is moved until it reads at 7 to 1, and 4.5 for quiet words.
So an app needs nothing for it. A button is coloured itself, and its words turn black or white. High contrast passes colour, see-through and shadow by.

Programs outside the kernel get the same: the desktop tells them whether their sheet is dark and sends the looks of their buttons
(`d_bst` in `prog/desk.txt`), and they draw again when those change.

**Everything** changes the theme itself, through the numbers of `apps/look.txt`. **Text size** is one for the whole desktop: on Large the four small
sizes are drawn and measured with letters 2 px larger on the same baseline (`txt_big`, `boot/gfx.p`), and what is laid out makes room by itself.

### The two bars

Press a bar, or Bars among the tools, which goes from one bar to the other. Its card has two choices of its own: **Floating** or **Attached** to the edge, and
**Always shown**, **Auto-hide** or **Hidden**. They are changes like any other, on a surface of their own (`LS_BARS` 204, key 1 the top bar, 2 the
dock: `LP_PLACE` 1 is attached, `LP_HIDE` 1 hides by itself, 2 is hidden), so Undo, Put back and `layout.txt` hold for them.

| | The room it keeps | How it comes back |
|---|---|---|
| Always shown | 66 px at the top, 72 at the foot; attached 48 and 60 | it is there |
| Auto-hide | none | the pointer rests against its edge for an eighth of a second; it stays while the pointer is on it or what it opened is open |
| Hidden | none | Super+B, which also takes it away again; Start brings the dock |

`toph` and `taskband` (`shell/desk.p`) are the room kept, which windows get or give back at once (`wm_fit`); `bar_foot` and `dock_head` are where the
bars end as they are drawn now, which is what a menu opens from and a press is measured against. Without a top bar that is always there
a full window keeps its own title. While the layout is edited both bars are there, and a right click on the desktop opens Edit layout without any.

### Title bars

`wt_lay` lays out the icon, the name and the buttons of a window, or its tabs in place of icon and name. All windows share one surface for
changes (`LS_TITLE` 205) and each moves by itself (`LS_WT` + its number). What a window has not stands in the row without any width, so a
place in the row is the same place in all of them. `wt_reg` answers what is pressed, from where things were drawn. Close can be moved, never hidden. A docked
panel keeps its own header.

### Menus

`cm_make` (`shell/ctx.p`) lays out every menu: as wide as its words need, never under 252 px. A right click while the layout is edited opens a menu
as always, and its entries are then dragged, and hidden with Delete, in place of being chosen. Changes are kept for one menu, by the words of an entry: the
desktop's, the dock's, each app's (`LS_MENU`, `LS_MENUA`). "Edit layout" and "Change this" stay, and a menu with nothing left is as it ships.

## Writing on glass

What is behind glass is never one colour. `ground.p` keeps the darkest and the lightest it can be, a channel at a time, and lays every sheet
over both. Brightness grows with each channel, so writing that reads on both ends reads on everything between: the ratio is known before
anything is drawn. `gnd_need` gives how solid a sheet has to be and `gnd_ink` how far ink has to move. The bars use it: `gnd_under` looks at what lies under
a bar, and its veil is as strong as the white or dark writing needs there and no stronger. With a graphics card the picture is not at hand; there
the veil stays as it was.

## The tests of colour

`tests/test_ground.py map` reads every line of words on every screen of the control walk, in light, dark and the other themes, against what is
behind it in its worst 32 pixels. 4.5 to 1 is the floor, 2.9 for a control that waits. `glass` checks `ground.p` with random stacks over random
backdrops. `colour` checks the purpose colours: writing on each fill, one lightness for all, and told apart by eyes that see red, green or blue poorly.

## The tests of spacing

`tests/space.py` measures what was drawn: every line of words, the sheet it stands on and every control. Words do not run into
each other, and they keep clear of the edge of their control. What is written alone in a button stands in the middle of its height. Like
controls in a row have like gaps, and no control lies half over another. `tests/test_ground.py map` runs these rules over every screen it
reads, `tests/test_space.py` over every packaged app at 1920 by 1080 and at 1280 by 720. Cards and tiles of games are left out.

## An app

`apps/frame.p` is what an app needs to be laid out: it says what there is, `fm_solve` finds every place, and the app draws its own parts there.
`python3 tools/genapps.py new` makes an app that is written this way.

```
fn hello_places
  fm_begin()
  r = el_open(EK_COL, 255)
  el_pad(r, 6, 4, 4)                                   ; room at the sides, above and below, and between, in steps (el_sp)
  i = fm_tools()                                       ; a row of tools
  i = fm_word_tool(1, 70, 34 << 16 | AT_HELLO_SAVE, 0) ; region 1, 70 wide, its picture and its word, not lit
  fm_gap(1)
  i = fm_tool(2, 40, 192 << 16)                        ; a picture alone
  el(i, EC_RANK, 4)                                    ; leaves before others where it is narrow
  el_close()
  i = fm_part(1, 200, 600, 100)                        ; what the app draws itself: key 1, 200 wide at least, 600 if there is room
  el(i, EC_GROW, 1)
  el(i, EC_GROWY, 1)
  el_close()
endfn
```

In `draw`: `hello_places()`, `fm_solve(A_HELLO, x, y + TITLEH, w, h - TITLEH)`, `fm_draw(A_HELLO, win)`, and then for each part `i = fm_at(1)` and
`fm_x(i)`, `fm_y(i)`, `fm_w(i)`, `fm_h(i)`. **A width of 0 means that the part is not to be seen**: hidden by the person, or left out for want of
room. Clicks come with the region's number as they always did. `fm_off(id, why)` after `fm_draw` dims a tool and says why, `fm_word` writes an app's string
cut to a width, and `fm_beside` is the whole frame of an app that is a list at the left and what is chosen beside it.

What the app gets for it: a tool shows its picture alone when its word has no room (and says the word when it is pointed at), nothing stands on
anything else, and in Edit layout each tool and part is moved, resized and hidden. The keys of parts and tools are what an edit is kept under, so a
number that was used for one thing is not given to another.

The same source runs in the desktop and as a program of its own: `prog/lay.p` asks the desktop for the edits of its window (`d_lay`) and, while the layout
is being edited, tells it where its parts are.

Written this way: Notes, Files, Text Editor, Calculator, Calendar, Images, Sheets, Writer, Slides, PDF Reader, Photos, Contacts, Reminders,
Dictionary, Font Book, Music, Video, Paint, Recorder, Sticky Notes, Clock, Zip, USB drive, Backup, and the pages of Settings (`apps/setpages.p`).

## What is not there yet

In the shell: Start, the panels at the right edge, the Notification Centre, widgets and sign-in still place themselves by hand. Of the apps: the Browser, the
Terminal, Task Manager, Theme Maker, the games and the three modes. All of them take the colours and shapes of the editor already. The dock is as
wide as what is on it, and an app taken off it shows there again while it runs. A window is never narrower than 360 (`MINW`).
