# Window management

Windows are handled as Windows 11 handles them. `Win` is the Super or Windows key.

## Pointer

| Do | Result |
|---|---|
| Drag any edge or corner | Resize. Snapped windows of one group share their borders, so dragging a border resizes the neighbours too |
| Double-click the top or bottom edge, or drag it to the screen edge | As tall as the screen |
| Double-click a title bar | Maximise or restore |
| Drag a title bar to a side, a corner or the top | Half, quarter or maximise |
| Drag a title bar towards the top middle | A bar of snap layouts; drop on a zone |
| Rest on the maximise button | Snap layouts (six on screens 1600 wide or more, four below) |
| Right-click anything | A menu of what can be done there, see below |
| Right-click a title bar | Restore, move, size, minimise, maximise, always on top, on all desktops, close |
| Super+B | Shows the bars that hide, and takes them away again (`docs/LATTICE.md`, "The two bars") |
| Rest on an open app in the dock | Previews of its windows and of its snap group |
| Drag a window past the side or the bottom of the screen | It hangs over the edge; let go, its title stays within reach |
| Dock: the two sheets at its right end | Task View |
| Right-click an empty part of a bar | Task View, show desktop, Task Manager, System Monitor, Settings |
| Window menu: Shake to minimise | Off to begin with, as in Windows 11. When on, shaking a title bar minimises the other windows |

After a window is snapped, the other windows are offered for the empty places (Snap Assist).

The tabs in a title bar are in `docs/TABS.md`.

The desktop holds 15 windows (`WMAXW`, `shell/wm.p`), panels such as Quick settings among them. What is asked for past that does not open; a
notice above the dock says so for six seconds and stays behind the bell (`full_say`, `shell/notes.p`), and `open` in the Terminal says it too.

## The menu of the right button

One menu serves everything (`shell/ctx.p`): the desktop, the dock and its apps, the top bar and each of its buttons, the app drawer, title bars,
and what is inside a window. The menu key and Shift+F10 open it for the window in front; the arrow keys, Enter and Escape work it. An entry that cannot be
used now is pale and says why.

An app adds its own entries in `<app>_right(win, hit)`, called from `apps_right` (`apps/apps.p`): `ctx_new`, then `ctx_ctrl` for something a Ctrl
key does, `ctx_hit` for something one of its controls does, `ctx_sep` between groups, and `ctx_show`. So an entry is always a second way to
something the app already does, never a feature of its own. `ctx_line` is the menu of a line of text. An app that lists nothing gets the menu of
its window.

The menus of the top bar are the same menu, hung under a title. File, Edit and View ask the app in front (`<app>_bar(win, 1 to 3)`) and show its
entries first, then what the desktop has for every app. With one open, resting on another title or pressing Left and Right goes to that one. An app
without entries needs nothing. A program that does not answer in a third of a second is not waited for. Checked by `tests/test_menus.py`.

## Keys

| Keys | Result |
|---|---|
| F6, Shift + F6 | Go round the controls; Ctrl + Tab does it too, but goes from tab to tab in a window with several |
| Win + arrows, Ctrl + arrows | Snap, maximise, restore, minimise. While text is typed, Ctrl + Left and Right stay with the text |
| Win + Shift + Up, Down | As tall as the screen, and back |
| Win + Z, then two numbers | Choose a layout, then a zone |
| Alt + Tab, Alt + Shift + Tab | Switch windows and snap groups; let go of Alt to choose |
| Ctrl + Alt + Tab | The switcher stays open |
| Alt + Esc | Bring the window at the back forward |
| Alt + Space | The window's menu |
| Alt + F4 | Close |
| Win + Tab | Task View: windows and desktops; drag a window onto a desktop |
| Win + Ctrl + D, F4 | New desktop, close desktop (up to eight) |
| Win + Ctrl + Left, Right | Desktop before, after |
| Win + 1..4, with Shift | Go to a desktop, take the window there |
| Win + D | Show desktop, and back |
| Win + M, Win + Shift + M | Minimise all, bring back |
| Win + Home | Minimise all but the window in front, and back |
| Win + , | Look at the desktop while Win is held |

## Not as in Windows 11

- The small pictures of windows are taken when a switcher opens; they do not move while it is open.
- One screen only, so there are no keys or layouts for a second monitor.
- Win + 1..4 go to desktops (in Windows they open taskbar apps).

Code: `shell/ctx.p`, `shell/snap.p`, `shell/switch.p`, `shell/wm.p`. Checked by `tests/test_windows.py`.

## Screenshots

**Super+Shift+P**, or the eye at the top left, switches privacy mode on and off: what is private on the screen is covered (`docs/PRIVACY.md`).

**Print Screen**, or Super+Shift+S, stops the picture on the screen and darkens it (`shell/snip.p`). The window under the pointer is
outlined: a press takes it, whole even when others lie over it. Dragging takes an area; beside the pointer a magnifier shows the pixel it
is on, the size and the colour. Space makes the area move with the pointer, the arrows move its corner by a pixel, Esc starts again, and
letting go copies. Enter or Print Screen takes the whole screen. The bar in the dock's place has freehand (what is outside the shape
turns white), the whole screen, the same area again, a delay of 3, 5 or 10 seconds (choose first, then open the menu that is to be in the
picture), the pointer on or off, and a colour picker that copies `#RRGGBB`.

| Keys | Result |
|---|---|
| Print Screen, Super + Shift + S | Choose what to take |
| Shift + Print Screen | The whole screen at once |
| Alt + Print Screen | The window in front at once |

What is taken goes to the Paste History and **nowhere else**. A card in the corner says so for some seconds (`shell/snipcard.p`), with
Mark up, Keep on top, Save and delete; Save is what puts a file in Pictures/Screenshots (`shell/shot.p`).

**Mark up** (`shell/snipmark.p`): pen, highlighter, arrow, box, text, number, cover, crop, five colours, undo and redo. Copy makes a new
entry; the first picture stays. Cover is a solid box written over the pixels, so the copy holds nothing of what was under it. Esc goes back
without a copy, and the drawing is there again when the same picture is opened from the card.

**Keep on top** leaves up to three pictures in front of the windows; they can be dragged, and the pointer over one shows mark up, copy, close.

How it works: the screen is copied at the end of a normal frame, before brightness and night light and without the pointer, so neither is in
the picture (`scg_freeze`). When a graphics card draws the desktop the frame is read back from the card (`gpu_read` in `gpu/exec.p`, called in
`boot/main.p`). A capture shows what the screen shows and no more. The sign-in and lock screens cannot be taken. The memory, 32 MB, is taken at
the first use (`kernel/LATE`); without that much free the line at the top says so. Packing is spread over the next rounds of the desktop, and
done at once when something is pasted or saved first. There is no recording of the screen.

## Paste History and the emoji keyboard

**Super+V** opens the Paste History next to the pointer (`shell/clips.p`): the last 25 things that were copied, the newest first, with a small picture of a
picture, the app each came from and when. Typing searches; Tab goes through the kinds (all, text, pictures, files, links). Enter or a press puts one where the
keys are, Shift+Enter without its style. Ctrl+P or the pin keeps one, Delete or the bin takes it out, Clear all leaves only what is pinned. The list is in
memory and gone after a restart; what is pinned, pictures too, is written to `/clips` on the sealed volume (`shell/clipkeep.p`), beside the home folder,
where no app can open it. Pictures lie in 16 MB (`shell/clippic.p`); the oldest go first when that is full. An app can ask for the clipboard, which is the last
thing copied, and has no call for the list. A password field never copies, so a password cannot get there from one.

**The mouse.** Text, pictures and files can be dragged into another window (`shell/carry.p`, [APPS.md](APPS.md), "Copy and paste"); what is dragged is on the
clipboard afterwards and in the Paste History. The middle button over a line of text pastes what is chosen in the window in front, as on Linux.

**Super and full stop** opens the emoji keyboard (`shell/emoji.p`): typing searches by name and by other words, Tab goes round the groups, the first group is
what was used lately (kept in `/emoji`), the last one the pound, the euro, letters with marks and other signs. It stays open until Esc. The pictures are made
from Google's Noto Color Emoji by `tools/mkemoji.py` (`assets/EMOJI-LICENSE.txt`). Flags, families and skin colours are several letters of Unicode each and
are not there.
