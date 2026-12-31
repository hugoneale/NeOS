# NeOS core apps and the app SDK

Seven apps ship in NeOS 0.13, all written in P-Type and built by the self-hosted compiler: **Files, Settings, Text Editor, Terminal, Calculator, Image Viewer, Task Manager**. They share one small SDK (`apps/sdk.p`), one file system interface (`apps/vfs.p`) and the widget logic library **uW** that lives in P-Type itself ([`lib/uw.p`](https://github.com/hugoneale/P-Language/blob/claude/project-thread-bul7ai/lib/uw.p), part of the uP library sister).

| | |
|---|---|
| ![Files](img/apps-files.png) | ![Terminal](img/apps-terminal.png) |
| ![Editor](img/apps-editor.png) | ![Settings, dark](img/apps-settings-dark.png) |
| ![Calculator](img/apps-calculator.png) | ![Images](img/apps-viewer.png) |
| ![Task Manager](img/apps-taskmgr.png) | ![Start](img/apps-start.png) |
| ![P-Type Studio](img/apps-studio.png) | |

## Adding an app

A new app is a folder, `pkg/<name>/`, and nothing else: no line in `apps/apps.p`, `apps/sdk.p`, `apps/strings.txt`, `prog/PROGS` or
`tools/gentext.py`. Two people can add apps side by side without touching the same file. `tools/genapps.py` reads the folders and makes
what the builds need; `python3 tools/genapps.py new <name> <number> [prefix]` starts one that opens, says its name and counts.

```
pkg/clock/app.txt       what it is (below)
pkg/clock/clock.p       its code, compact P-Type; several .p files are taken in the order of their names
pkg/clock/strings.txt   its words: CLK_START|Start  (optional)
```

`app.txt`, one `key value` a line:

| key | holds |
|---|---|
| `id` | its number, 32 to 255. It never changes once released: settings and habits remember apps by number. Take one from the block your work was given (below) |
| `name` | what stands in its title bar, the app drawer, Settings and `open` in the Terminal |
| `short` | under its icon when the name is long (optional, at most 14 letters) |
| `size` | width and height of its window when it opens |
| `icon` | the number of a drawing in `shell/icons.p`, then what the app is for: `violet blue green amber rose slate teal yellow` (docs/DESIGN.md, section 7) |
| `group` | the heading it stands under in the app drawer: `everyday`, `work`, `make`, `play` or `system` (optional, everyday) |
| `prefix` | 2 to 8 letters that every function, constant, static and string of the app starts with |
| `rights` | what its program may ask of the desktop, as in `prog/PROGS`: `fr` read the user's files, `fw` change them, `st` change settings, `sy` system, `op` open other apps, `ag` agents, `ac` account and drive, `nx` looks, devices and chats, `px` show a picture, `rd` a USB stick's sectors, read only ([USB.md](USB.md)); `-` for none |
| `folder` | the part of the user's files its file rights hold for, such as `/home/neo/Music`; `-` for none |
| `tick` | how often it hears that time has passed, in 30ths of a second; 0 never |
| `uses` | other sources it builds on, compact P-Type, by their paths from the top of the repository: the desktop's (`apps/files.p apps/pic.p`) or a folder several apps share (`media/mp3.p`). In the simulator each is built in once, so their names must be their own too (optional) |
| `raw` | the same in core P-Type, taken as they are: generated tables, usually under `build/` (optional) |
| `gen` | a command that makes such files before anything is built, run from the top of the repository (optional) |

Its handlers are found by their names, `<prefix>_` and:

```
init  win               the window has opened
draw  win x y w h       draw; register click regions while drawing
click win hit x y       a click landed on region `hit` (0 = background); click_mods() says which keys were held: 4 ctrl, 8 shift
key   win c mods        the focused window got a key (ASCII, 8 backspace, 13 enter, 27 esc, 200-203 arrows; mods 1 super, 2 alt, 4 ctrl)
tick  win               time has passed (optional)
open  win ino           show this file or folder (optional)
unsaved win -> i64      1 while it holds work that is not saved (optional)
may_close win -> i64    0 keeps the window open: say why in the window (optional)
leave win               the window is closing: the last moment to save (optional)
```

**One name space.** In the simulator all apps are one program, so an app keeps to its prefix: functions `clk_…`, constants and statics
`CLK_…`, strings `CLK_…` (used as `AT_CLK_…`). The generator refuses a name outside the prefix, a prefix or a number that is taken, and
a prefix the desktop itself uses (`files`, `set`, `cal` …). The app's number is the constant `A_<NAME>` everywhere (`A_CLOCK`), so one
app can open another with `launch(A_CLOCK)`.

**Where it runs.** In the NeOS image an app in a folder is a program of its own, outside the kernel and the desktop
([PROGRAMS.md](PROGRAMS.md)): `tools/build_progs.sh` builds it from `apps/sdk.p`, what it `uses`, its own files and `prog/sdk.p`, and
it is started from `/apps/<name>` on the drive. In the simulator its code is inside the desktop, so the same test scripts drive it. So
write it with the SDK alone: what the SDK cannot do in a program (the list is `prog/sdk.p` and `prog/desk.txt`) the app cannot do.

**Numbers.** 0 to 20 are the desktop's own apps, 21 to 31 are kept for it. From 32 on, in blocks so that work side by side does not
collide: 32-47 system tools and accessories, 48-71 the browser and the internet, 72-95 music, video and pictures, 96-119 office and
writing, 120-143 messages, mail and people, 144-167 games, 168-191 developer tools, 192-215 settings and maintenance, 216-255 free.

**Testing one.** `python3 tests/test_pkg.py` builds the simulator with every app in `pkg/` (and a hundred generated ones, to prove the
room) and opens them; add checks for a new app to a test of its own, written like `tests/test_apps.py`: `Sc().app('clock')` opens it
through the drawer, `.key`, `.click` and `.check(11, window * 128 + cell, value)` drive it and look at its cells.
`python3 tests/test_pkg.py --image` starts programs in the booted system.

**How many.** The desktop holds 256 app numbers. The drawer shows the apps in pages (dots under the grid, or the left and right arrow
keys while nothing is typed), Settings > Apps twenty to a page. What limits the count today is the system file: its code and the packed
programs share the 5 MiB below the image's statics (with the next P-Type 6 MiB, the size of a slot on an installed drive).
`tools/build-os.sh` prints the room left (`tools/addprogs.py`): 560 KB with the programs of today, 1.8 MB with the next P-Type. A hundred generated apps of a few lines each took 95 KB of it together,
because what programs share packs away; an app's own code costs about a third of its size.

## Writing one of the desktop's own apps

The twenty apps the desktop itself names (`apps/sdk.p`) are older than the folders and are dispatched by hand. A new app does not go
here. An app is four handlers in `apps/<name>.p` (compact P-Type, lowered by `p op` in `tools/build_apps.sh`; the order is in `apps/PARTS`):

```
<app>_draw  win x y w h     draw into the frame; register click regions while drawing
<app>_click win hit x y     a click landed on region `hit` (0 = background); x y are screen coordinates
<app>_key   win c mods      the focused window got a key (ASCII, 8 backspace, 13 enter, 27 esc, 200-203 arrows; mods 1 super, 2 alt, 4 ctrl)
<app>_tick  win             once per shell tick
```

plus `<app>_init win` on open, one line per entry point in `apps/apps.p` (P-Type has no function pointers yet, see PTYPE-NEEDS 22), an id in `apps/sdk.p`, a name in `tools/gentext.py`, and strings in `apps/strings.txt`.

State lives in 128 cells per window (`as_get win k` / `as_set win k v`) or in the app's own `static` buffers. Settings are shared (`set_get S_...`).

**Widgets** (all in `apps/sdk.p`, all themed light or dark with the accent colour): `appcard`, `btn` / `btns`, `key_btn`, `toggle`, `slider`, `tfield`, `bar`, `sep`, `row_bg`, `file_icon`, text helpers `dk` (app string), `dt` (buffer), `dtf` (cut to width), `dsc`/`dkc` (centred), `dsr`/`dkr` (right aligned), `dnum`. Each widget registers its click region with `hit id x y w h`; the shell gives your `_click` the region id, so a click and a key press are the same event for most apps.

**P-Type notes.** Calls take 6 argument slots, so widgets read the frame buffer from `static FB`, take the current window from `cw()`, and pack extras (`pk radius colour opacity`, `fit width colour`); `hot_set` and `kind_set` are one-shot flags for the next button.

## File system

`apps/vfs.p` is the only way apps touch files: `vfs_find / make / read / write / trunc / remove / rename / copy / list / path / resolve`, inodes are small integers (root is 1). It is a tree in memory (up to 32 MB in 8,190 files and folders, `VARENA` and `VMAXINO`; larger files stay on the drive, see "Music, films and photos" below; when it is full the gaps deleted files left are closed), kept on the sealed drive by `shell/persist.p` and seeded with a home folder, documents, pictures and `/etc`, `/system`. An app that replaces a file's whole contents uses `afs_put`: when there is no room it answers 0 and the old contents stay. `tests/test_vfs.py` checks the tree with random steps.

### Music, films and photos: files kept on the drive

The memory tree holds 32 MB, which is plenty for documents and nothing for a film. So in the NeOS image a file of more than 2 MB
(`VBIGAT`) under `/home` has its name, size and place in the tree like any other, and its bytes on the drive alone, under the same
path (`shell/bigfile.p`). `vfs_big(i)` says whether a file is one of these. What an app has to know:

- **Nothing changes in how it is called.** `afs_read`, `afs_write`, `afs_put`, `vfs_trunc`, `vfs_remove`, `afs_rename`, `vfs_move` and
  `vfs_copy` work on these files as on any other: a program's request goes to the desktop, and the desktop reads or writes the drive.
  A file that grows past 2 MB, or that no longer fits in memory, moves to the drive by itself.
- **Read it in pieces.** A song or a film does not fit in a program's memory either: read what is needed (`afs_read(i, off, dst, n)`),
  not the whole file. One request carries 4,032 bytes; `afs_read` asks as often as it takes.
- **It grows at its end.** A write may start anywhere up to the file's size, not beyond it. It can be emptied (`vfs_trunc(i, 0)`) but
  not cut to another length. `afs_put` replaces it whole (up to 128 KB, as for any file).
- **A copy takes time.** `vfs_copy` answers at once with the new file, which then grows a piece at a time as the desktop copies it
  on the drive. Its size says how far it is. Until it is whole it reads as empty and takes no writes, and a PC that goes off in between
  has no such file at the next start.
- **Out of `/home` they cannot go**, not as a copy either: nothing outside it is saved. `vfs_move` and `vfs_copy` answer 0.
- **How large:** one file up to about 1 GB (NeFS), all of them together as much as the drive has free. The simulator has no drive
  and no such files: there a file stops at the 32 MB of memory.

- **How fast:** a program's reads and writes reach the desktop 4 KB a request (the size of every request, `kernel/usrv.p`), and the
  desktop answers a few requests each round. That is enough to play music and too slow for a film at full rate; a request that
  carries more than one page is the next step and belongs to the kernel. Writes are gathered and reach the drive 64 KB at a time.

`tests/test_bigfiles.py` writes a 6 MB file into `/home/neo/Music` from an app, reads it back, restarts, copies it until the folder
holds 42 MB, then moves, renames and removes, checking the drive with the independent reference each time.

## Carrying files with the mouse

In Files a file, a folder or everything chosen can be taken with the mouse to a place at the left, a folder in the list, a step of the
path, another tab or the bin. It moves there; with Ctrl held as the button comes up it is copied; one Undo takes it back; Escape lets go.

`shell/carry.p` does the part of the desktop for every app. An app says in each picture where files can be picked up and where they can be
let go: `carry_area(id, x, y, w, h, what)`, what 1 for picking up, 2 for taking, 3 for both, 6 for a whole list. Then:

| Handler of the program | When | What it does |
|---|---|---|
| `app_drag(win, id)` | the pointer moved with the button down on such an area | picks the files (`fop_pick`) and answers `carry_give(win, file, how many)`; no answer, nothing is carried |
| `app_drop(win, id, mods)` | the button came up over an area that takes files | asks for them with `fop_picked` and does with them what it may; mods 4 Ctrl, 8 Shift |

The desktop moves nothing itself, and an app hears of files only when the user lets them go over it.
`python3 tests/test_carry.py` checks where the files are afterwards, and `tests/test_os_files.py` does it once in the booted system.

## Search inside files

The search field of Files (Ctrl+F) lists names at once and then, from two letters on, the files that hold the words, each with the line
they stand in. `apps/seek.p` does it: small files first, then those over 1 MiB, 256 files at most, and never what is in the Recycle bin
unless the search began there.

- **What is read:** text files (UTF-8, Windows' UTF-16, the old one-byte letters) and documents that are a `.zip` of XML: Word, Excel,
  PowerPoint with its notes, OpenDocument, e-books. **Not read:** PDF, the older `.doc` and `.xls`, a `.zip` with other files in it, and
  anything with a zero byte in its first 4 KiB.
- **How it compares:** everything becomes plain letters first, so "cafe" finds "café", capitals do not matter, and a line end counts as a
  space. A word that Word keeps in several pieces is one word.
- **There is no index.** Every search reads the files again, so nothing about them is kept anywhere. A folder with very many files takes
  a while; what is found shows as it comes.
- **Where it runs:** in the process of Files, in slices of 60 ms between two events (`app_work` in `prog/rt.p`). Programs that bring
  `apps/files.p` for its small functions get `apps/seek_none.p` instead.

`python3 tests/test_seek.py` holds the reader against the same search in Python, against documents made by other programs and against
damaged ones. `python3 tests/test_os_seek.py` does it in the booted system.

## Zip files

**Zip** (`pkg/zip`) shows what is in a `.zip`, unpacks all or some of it, and packs what is chosen in Files (the Zip button there). It is
the code that makes sense of a `.zip`, and it runs in a process that can touch the home folder and nothing else (the search inside files
borrows its unpacking, `a_unpack.p`, for documents).

- **Unpacking** goes into a new folder beside the `.zip`, so nothing is ever replaced. A name is taken apart at its slashes and each part
  is looked up from that folder on; `..` and an empty part are passed over, so no file can land outside. A file whose check sum is wrong
  is taken away again and counted. It reads stored and deflated files and the long records of large archives; not files with a password
  or packed another way (they are counted), and 4096 files and folders at most.
- **Packing** (deflate, 64 KiB a block) comes out a few per cent larger than zlib's usual level. Stop, or a drive that is full, takes the
  half-made file or folder away.
- Names are kept to 31 plain letters; dates in a `.zip` are not kept when it is unpacked, because files in NeOS have none yet.

`python3 tests/test_zip.py` holds both directions against Python's zlib and zipfile, with damaged data too, then drives the app in the
simulator. `python3 tests/test_os_files.py` does it in the booted system, with several files moved, binned and brought back first.

## File jobs

Copying, moving, sending to the Recycle bin, putting back, deleting for good and emptying the bin are jobs of `apps/fileop.p`. Files
picks the files (`fop_pick`, two bytes each) and starts one with `fop_batch`: a copy, a move, a trip to the bin or back, or a delete of
up to 2048 files, all of them or none. `fop_copy`, `fop_move` and `fop_delete` are the same for one. The engine does a slice of it per shell tick (2 MiB copied or 48 things removed),
so the desktop keeps moving, and only one job runs at a time (`fop_busy`).

- **Small jobs show nothing.** The first slice runs inside the call, so a job that fits in it is over before Files draws again. A window
  (`A_MOVE`, "File progress", not in the app lists) opens only when a job is still running after 400 ms.
- **What the window shows is measured.** The bar is the bytes copied in memory plus, when a drive is mounted, the bytes of the job that
  `shell/persist.p` has written to it (`pst_mark`, one version per inode); a move is done in memory at once, so its bar is the drive
  alone. The name is the file being worked on, a file lands in the picture when a real one is finished, and a job waiting for the drive
  asks for the save to start now instead of after the usual pause (`pst_hurry`).
- **One Undo for one job.** The undo list is the engine's (`fu_`), because Files is a program and the desktop does the work: what was done
  to several files at once is taken back at once. It holds 2048 files; the oldest job makes room.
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
| **Files** | Places sidebar, sorted listing, back/up, new folder/file, rename, copy/paste, cut and paste to move, delete, undo, several files at once (Ctrl or Shift with a click, Shift with an arrow, Ctrl+A), Zip, keyboard, open in Editor or Images, drive usage; a search through names and what is inside files; carrying files with the mouse; long copies, moves and deletes show their progress in a window (all below) | Missing: thumbnails of pictures, a second window |
| **Settings** | 9 pages: Screen and sound (brightness, night light, volume), Look (the three themes as pictures of themselves, light or dark, colour, corners, colours that follow sound, and the way to VEGA for a look in words), Network (is the cable connected; Wi-Fi and Bluetooth say that they are not available), Privacy and security (NeSecure wipe policy, default never wipe; telemetry off; VEGA; auto-lock), Apps, Accessibility (reduce motion, high contrast flag), Time and language (24-hour clock), Accounts (change the login password), About and updates | Real effects: brightness, night light, theme, accent, reduce motion, clock format, auto-lock, password. Saved only until their driver exists: volume, wipe policy, diagnostics |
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
