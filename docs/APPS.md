# NeOS core apps and the app SDK

Seven apps ship in NeOS 0.11, all written in P-Type and built by the self-hosted compiler: **Files, Settings, Text Editor, Terminal, Calculator, Image Viewer, Task Manager**. They share one small SDK (`apps/sdk.p`), one file system interface (`apps/vfs.p`) and the widget logic library **uW** that lives in P-Type itself ([`lib/uw.p`](https://github.com/hugoneale/P-Language/blob/claude/project-thread-bul7ai/lib/uw.p), part of the uP library sister).

| | |
|---|---|
| ![Files](img/apps-files.png) | ![Terminal](img/apps-terminal.png) |
| ![Editor](img/apps-editor.png) | ![Settings, dark](img/apps-settings-dark.png) |
| ![Calculator](img/apps-calculator.png) | ![Images](img/apps-viewer.png) |
| ![Task Manager](img/apps-taskmgr.png) | ![Start](img/apps-start.png) |
| ![P-Type Studio](img/apps-studio.png) | |

## Writing an app

An app is four handlers in `apps/<name>.p` (compact P-Type, lowered by `p op` in `tools/build_apps.sh`; the order is in `apps/PARTS`):

```
<app>_draw  win x y w h     draw into the frame; register click regions while drawing
<app>_click win hit x y     a click landed on region `hit` (0 = background); x y are screen coordinates
<app>_key   win c mods      the focused window got a key (ASCII, 8 backspace, 13 enter, 27 esc, 200-203 arrows; mods 1 super, 2 alt, 4 ctrl)
<app>_tick  win             once per shell tick
```

plus `<app>_init win` on open. Then add one line per entry point in `apps/apps.p` (P-Type has no function pointers yet, see PTYPE-NEEDS 22), an id in `apps/sdk.p`, a name in `tools/gentext.py`, and strings in `apps/strings.txt`.

State lives in 128 cells per window (`as_get win k` / `as_set win k v`) or in the app's own `static` buffers. Settings are shared (`set_get S_...`).

**Widgets** (all in `apps/sdk.p`, all themed light or dark with the accent colour): `appcard`, `btn` / `btns`, `key_btn`, `toggle`, `slider`, `tfield`, `bar`, `sep`, `row_bg`, `file_icon`, text helpers `dk` (app string), `dt` (buffer), `dtf` (cut to width), `dsc`/`dkc` (centred), `dsr`/`dkr` (right aligned), `dnum`. Each widget registers its click region with `hit id x y w h`; the shell gives your `_click` the region id, so a click and a key press are the same event for most apps.

**P-Type notes.** Calls take 6 argument slots, so widgets read the frame buffer from `static FB`, take the current window from `cw()`, and pack extras (`pk radius colour opacity`, `fit width colour`); `hot_set` and `kind_set` are one-shot flags for the next button.

## File system

`apps/vfs.p` is the only way apps touch files: `vfs_find / make / read / write / trunc / remove / rename / copy / list / path / resolve`, inodes are small integers (root is 1). It is a tree in memory (up to 32 MB in 2,046 files and folders, `VARENA` and `VMAXINO`; when it is full the gaps deleted files left are closed), kept on the sealed drive by `shell/persist.p` and seeded with a home folder, documents, pictures and `/etc`, `/system`. An app that replaces a file's whole contents uses `afs_put`: when there is no room it answers 0 and the old contents stay. `tests/test_vfs.py` checks the tree with random steps.

## What each app does

| App | Done | Windows 11 parity notes |
|---|---|---|
| **Files** | Places sidebar, sorted listing, back/up, new folder/file, rename, copy/paste, delete, keyboard, open in Editor or Images, drive usage | Missing: drag and drop, tabs, thumbnails, search, cut, recycle bin |
| **Settings** | 9 pages: System (brightness, night light, volume), Personalisation (theme, accent), Network (is the cable connected; Wi-Fi and Bluetooth say that they are not available), Privacy and security (NeSecure wipe policy, default never wipe; telemetry off; VEGA; auto-lock), Apps, Accessibility (reduce motion, high contrast flag), Time and language (24-hour clock), Accounts (change the login password), About and updates | Real effects: brightness, night light, theme, accent, reduce motion, clock format, auto-lock, password. Saved only until their driver exists: volume, wipe policy, diagnostics |
| **Text Editor** | 16 KiB document, line numbers, mouse and arrow caret, Ctrl+S, Ctrl+F find, New, Save as | Missing: selection, clipboard, undo, tabs, wrap, big files |
| **Terminal** | neosh with ls, cd, cat, echo > and >>, mkdir, touch, rm -r, cp, mv, tree, ps, kill, agent, open, edit, view, calc, history, lock, restart, poweroff; history, Tab completion, scrollback; tiles with Super+T | Missing: pipes, scripts, environment, real processes (needs the kernel's ring 3) |
| **Calculator** | Fixed point with 4 decimals, checked overflow and divide by zero, percent, negate, history | Missing: scientific and programmer modes |
| **Image Viewer** | PNG, JPEG (baseline and progressive, turned the way the camera says), 24-bit `.bmp` and `.nim`; larger pictures are averaged down to 640 x 480; fit and 25 to 800 % zoom, previous and next in the folder | Missing: rotate, slideshow, full resolution when zoomed |
| **P-Type Studio** | The five screens of P-Type's own Studio: a map of both compilers, the change on its way with its proof, functions from source to machine code, speed against C by version, every experiment. Arrows, Enter and presses | It shows the P-Type of `apps/studio.txt`; `python3 tools/genstudio.py refresh` asks the P-Type next door again. It changes nothing |
| **Task Manager** | Processes (window, pixels painted per frame, state memory, End task), Performance (paint load over time, windows, uptime, file system) | Paint and memory are measured from the apps; CPU and process data arrive with the kernel's process table |

## Settings the shell reads

Brightness and night light tint the final frame (`apps_post`), reduce motion runs the motion clock 12 times faster, the clock format changes the top bar, auto-lock returns to the login screen after idle time, Change password re-keys the login hash.

## Tests

`python3 tests/test_apps.py` drives the real shell in the simulator through Start, keys and clicks and checks app state with the simulator's `E` checks (11 app cell, 12 inode size, 13 setting). `python3 tools/make_app_shots.py` regenerates the screenshots above.

## Behind the panels

| For | Calls | File |
|---|---|---|
| System resources | `sys_get(SYS_…)`, `sys_hist(curve, 0..59)` | `shell/pstbump.p` |
| Active tasks | `tk_count`, `tk_name(i, dst)`, `tk_get(i, TK_…)`, `tk_end(i)` | `apps/tasks.p` |
| Agents | `agx_…`, with `agx_pause(i, on)`, `agx_paused(i)`, `agx_pause_all(on)` | `shell/agentui.p` |
| JEPA | `rfx_get(k)` | `apps/tasks.p` |
| Chats | `ch_count`, `ch_file(i)`, `ch_who(f)`, `ch_new(who)`, `ch_send(f, text)`, `ch_busy`; the text is the file itself | `apps/chat.p` |
| Changing the interface | `lk_…`, see [LOOK.md](LOOK.md) | `apps/look.p` |
| Other devices | `dv_…`, see [DEVICES.md](DEVICES.md) | `apps/link.p` |
