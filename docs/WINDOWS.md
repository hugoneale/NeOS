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
| Right-click a title bar | Restore, move, size, minimise, maximise, always on top, on all desktops, close |
| Rest on a taskbar icon | Previews of its windows and of its snap group |
| Taskbar: the two sheets | Task View |
| Taskbar: the sliver at the right end | Show desktop |
| Window menu: Shake to minimise | Off to begin with, as in Windows 11. When on, shaking a title bar minimises the other windows |

After a window is snapped, the other windows are offered for the empty places (Snap Assist).

## Keys

| Keys | Result |
|---|---|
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

Code: `shell/snap.p`, `shell/switch.p`, `shell/wm.p`. Checked by `tests/test_windows.py`.
