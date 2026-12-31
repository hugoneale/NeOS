# NeOS core apps and the app SDK

Seven apps ship in NeOS 0.13, all written in P-Type and built by the self-hosted compiler: **Files, Settings, Text Editor, Terminal, Calculator, Image Viewer, Task Manager**. They share one small SDK (`apps/sdk.p`), one file system interface (`apps/vfs.p`) and the widget logic library **uW** that lives in P-Type itself ([`lib/uw.p`](https://github.com/hugoneale/P-Language/blob/claude/project-thread-bul7ai/lib/uw.p), part of the uP library sister).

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

## File jobs

Copying, moving, sending to the Recycle bin, putting back, deleting for good and emptying the bin are jobs of `apps/fileop.p`. Files
starts one with `fop_copy`, `fop_move` or `fop_delete`; the engine does a slice of it per shell tick (2 MiB copied or 48 things removed),
so the desktop keeps moving, and only one job runs at a time (`fop_busy`).

- **Small jobs show nothing.** The first slice runs inside the call, so a job that fits in it is over before Files draws again. A window
  (`A_MOVE`, "File progress", not in the app lists) opens only when a job is still running after 400 ms.
- **What the window shows is measured.** The bar is the bytes copied in memory plus, when a drive is mounted, the bytes of the job that
  `shell/persist.p` has written to it (`pst_mark`, one version per inode); a move is done in memory at once, so its bar is the drive
  alone. The name is the file being worked on, a file lands in the picture when a real one is finished, and a job waiting for the drive
  asks for the save to start now instead of after the usual pause (`pst_hurry`).
- **Cancel is safe.** A cancelled copy removes what it had made, a cancelled move goes back under its old name, a cancelled delete for
  good stops and the count says how many are gone. Closing the window does not stop the job.
- **A failure says so.** No room, an original that went away, or a drive that could not be written end the job as failed: a copy is
  taken away again, a move is put back, and the window stays open with the reason until it is closed. A job that failed before its
  window opened says it in the status line of Files.
- **Motion.** Time is `mo_clock()`; with Reduce motion on nothing travels and the bar alone moves. The pictures are `icon()` calls, so
  they follow the icon set in use.

![File progress: dark, waiting for the drive, a failure, a delete for good, Reduce motion](img/file-jobs.png)

`python3 tests/test_fileop.py` checks all of this in the simulator, with a made-up drive (`J 100 n`, `J 101 1` in `sim/sim_linux.p`).

## What each app does

| App | Done | Windows 11 parity notes |
|---|---|---|
| **Files** | Places sidebar, sorted listing, back/up, new folder/file, rename, copy/paste, cut (Ctrl+X) and paste to move, delete, keyboard, open in Editor or Images, drive usage; long copies, moves and deletes show their progress in a window (below) | Missing: drag and drop, thumbnails, a Cut button, more than one file selected |
| **Settings** | Home and 14 places in the list at the left, 101 pages, 595 settings: everything NeOS is meant to have. What works today is live, what another app or panel does opens there, and the rest is greyed out and says what it waits for. Search from any letter; "Show what is still coming" on Home hides what waits. See below | Real effects: brightness, screen size, night light, theme, light or dark, colour, corners, sound glow, reduce motion, high contrast, clock format, auto-lock, erase rule, both passwords, recovery key |
| **Text Editor** | 16 KiB document, line numbers, mouse and arrow caret, Ctrl+S, Ctrl+F find, New, Save as | Missing: selection, clipboard, undo, tabs, wrap, big files |
| **Terminal** | neosh with ls, cd, cat, echo > and >>, mkdir, touch, rm -r, cp, mv, tree, ps, kill, agent, open, edit, view, calc, history, lock, restart, poweroff; history, Tab completion, scrollback; tiles with Super+T | Missing: pipes, scripts, environment, real processes (needs the kernel's ring 3) |
| **Calculator** | Fixed point with 4 decimals, checked overflow and divide by zero, percent, negate, history | Missing: scientific and programmer modes |
| **Image Viewer** | PNG, JPEG (baseline and progressive, turned the way the camera says), 24-bit `.bmp` and `.nim`; larger pictures are averaged down to 640 x 480; fit and 25 to 800 % zoom, previous and next in the folder | Missing: rotate, slideshow, full resolution when zoomed |
| **P-Type Studio** | The five screens of P-Type's own Studio: a map of both compilers, the change on its way with its proof, functions from source to machine code, speed against C by version, every experiment. Arrows, Enter and presses | It shows the P-Type of `apps/studio.txt`; `python3 tools/genstudio.py refresh` asks the P-Type next door again. It changes nothing |
| **Task Manager** | Processes (window, pixels painted per frame, state memory, End task), Performance (paint load over time, windows, uptime, file system) | Paint and memory are measured from the apps; CPU and process data arrive with the kernel's process table |

## The plan behind Settings

`apps/settings.map` is the whole app as a plan: one line per setting, in the order of the screen. `apps/gensettings.py` packs it into
`build/setmap.p`, and `apps/setpages.p` draws every page from it, so a new page or setting needs no drawing code. The first sign of a
line says how far it is:

| Sign | Means | On the screen |
|---|---|---|
| none | not built yet | greyed out, with what it waits for (`@name`, listed at the top of the map) |
| `^` | in the works | greyed out, "Coming soon" |
| `~` | works in another app or panel | a button that opens it, or where to find it |
| `=` | works here | live |
| `:` | fixed on purpose | shown, cannot be changed |

To bring a waiting setting to life: put `=` before it, give it a name in the fourth field, and add that name to the live controls
(`sp_live` in `setpages.p` draws it, `set_click` in `settings.p` acts on it). The counts on Home and on every place follow by themselves;
`python3 apps/gensettings.py apps/settings.map --count` prints them. `SC_` and `SP_` in `build/setmap.p` are the numbers of places and
pages, for `settings_open` from anywhere in the shell. `tests/test_settings.py` opens every page and tries what works.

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
