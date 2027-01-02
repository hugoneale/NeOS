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
pkg/clock/tips.txt      what each control does, shown after two seconds: 118|Starts the timer.  (TIPS.md)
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
| `rights` | what its program may ask of the desktop, as in `prog/PROGS`: `fr` read the user's files, `fw` change them, `st` change settings, `sy` system, `op` open other apps, `ag` agents, `ac` account and drive, `nx` looks, devices and chats, `px` show a picture, `rd` a USB stick's sectors, read only ([USB.md](USB.md)), `bk` backup drives ([BACKUP.md](BACKUP.md)), `sn` play through the sound service, `mi` with `sn`: the microphone too (docs/AUDIO.md), `gm` fill the screen and read controllers (docs/GAMES.md); `-` for none |
| `folder` | the part of the user's files its file rights hold for, such as `/home/neo/Music`; `-` for none |
| `opens` | the ends of the names of files it opens, without the dot: `opens rtf`. Files, the app drawer and its previews hand such a file to its `open` handler instead of the Editor. The desktop's own apps claim theirs in `prog/OPENS`. Two apps cannot claim the same one: the build stops and names both (optional) |
| `tick` | how often it hears that time has passed, in 30ths of a second; 0 never |
| `uses` | other sources it builds on, compact P-Type, by their paths from the top of the repository: the desktop's (`apps/files.p apps/pic.p`) or a folder several apps share (`media/mp3.p`). In the simulator each is built in once, so their names must be their own too (optional) |
| `raw` | the same in core P-Type, taken as they are: generated tables, usually under `build/` (optional) |
| `gen` | a command that makes such files before anything is built, run from the top of the repository (optional) |
| `prog` | sources that go into its program only, after `prog/sdk.p`, where the last definition of a name wins: what a program does another way than the desktop, such as `media/playprog.p`, which reaches the sound service (optional) |
| `room` | memory of the desktop that its program needs a share of, as `NAME bytes` pairs. An app that reads picture files says `room VD 8388608 AMEM 33554432`: `VD` holds the file, `AMEM` is the JPEG decoder's work memory. Inside the desktop the app uses the desktop's own (optional) |
| `later` | names of large statics that have no memory when the program starts. The program asks with `late_room(a slice of one)` just before it uses that part, and hears 0 when the computer has none left (`prog/later.p`, `tools/laterprog.py`; Writer's pictures) (optional) |

Its handlers are found by their names, `<prefix>_` and:

```
init  win               the window has opened
draw  win x y w h       draw; register click regions while drawing
click win hit x y       a click landed on region `hit` (0 = background, at most 998: in the NeOS image larger numbers all arrive as 998); click_mods() says which keys were held: 4 ctrl, 8 shift
key   win c mods        the focused window got a key (ASCII, `LN_CHAR` + the Unicode number for any other letter, 8 backspace, 13 enter, 27 esc, arrows 200 left, 201 right, 202 up, 203 down; mods 1 super, 2 alt, 4 ctrl)
tick  win               time has passed (optional)
frame win               a game: time for the next picture (docs/GAMES.md; optional)
open  win ino           show this file or folder (optional)
unsaved win -> i64      1 while it holds work that is not saved (optional)
may_close win -> i64    0 keeps the window open: say why in the window (optional)
leave win               the window is closing: the last moment to save (optional)
kept  win               names what is there again when the app is opened the next time and after a restart (optional)
```

**What comes back.** `kept` is one list for both ways: each `kp_` function (`apps/keep.p`) writes when the window is to be kept and reads in
the new one. Begin with `if kp_ver(1) == 0` and `ret`, and raise the number when the list changes. `kp_cells(win, a, n)` are cells of the window, `kp_cell(win, k, lo, hi)`
one that must lie between two numbers, `n = kp_bytes(b, n)` text, `kp_sparse(b, n)` a large table that is mostly empty, `f = kp_file(f)` a file (its number changes
at a restart, its path does not). What is done only when it is back stands after `if kp_back() == 0` and `ret`. The list must be the
same length both ways, so a condition may hang only on what was listed before it. `kp_none()` says there is nothing to keep. Never list a
password or a key.

**One name space.** In the simulator all apps are one program, so an app keeps to its prefix: functions `clk_…`, constants and statics
`CLK_…`, strings `CLK_…` (used as `AT_CLK_…`). The generator refuses a name outside the prefix, a prefix or a number that is taken, and
a prefix the desktop itself uses (`files`, `set`, `cal` …). The app's number is the constant `A_<NAME>` everywhere (`A_CLOCK`), so one
app can open another with `launch(A_CLOCK)`.

**Where it runs.** In the NeOS image an app in a folder is a program of its own, outside the kernel and the desktop
([PROGRAMS.md](PROGRAMS.md)): `tools/build_progs.sh` builds it from `apps/sdk.p`, what it `uses`, its own files and `prog/sdk.p`, and
it is started from `/apps/<name>` on the drive. In the simulator its code is inside the desktop, so the same test scripts drive it. So
write it with the SDK alone: what the SDK cannot do in a program (the list is `prog/sdk.p` and `prog/desk.txt`) the app cannot do.

**Its tile.** An app that has something going on tells its live tile with `tile_say(win, st, pos, all, s)`: 1 playing or 2 paused, the
second it is at, how many there are, and up to 100 letters, the title and after a line feed who it is by. Music does. When the window
closes it is forgotten. What the tile looks like is drawn in `shell/tiles.p`.

**Numbers.** 0 to 20 are the desktop's own apps, 21 to 31 are kept for it. From 32 on, in blocks so that work side by side does not
collide: 32-47 system tools and accessories, 48-71 the browser and the internet, 72-95 music, video and pictures, 96-119 office and
writing, 120-143 messages, mail and people, 144-167 games, 168-191 developer tools, 192-215 settings and maintenance, 216-255 free.

**Testing one.** `python3 tests/test_pkg.py` builds the simulator with every app in `pkg/` (and a hundred generated ones, to prove the
room) and opens them; add checks for a new app to a test of its own, written like `tests/test_apps.py`: `Sc().app('clock')` opens it
through the drawer, `.key`, `.click` and `.check(11, window * 128 + cell, value)` drive it and look at its cells.
`python3 tests/test_pkg.py --image` starts programs in the booted system.

**How many.** The desktop holds 256 app numbers. The drawer shows the apps in pages (dots under the grid, or the left and right arrow
keys while nothing is typed), Settings > Apps twenty to a page. What limits the count today is the system file: its code and the packed
programs share the 5 MiB below the image's statics (with the present P-Type 11.7 MiB, the size of a slot on an installed drive).
`tools/build-os.sh` prints the room left (`tools/addprogs.py`): 560 KB with the programs of today, 1.8 MB with the next P-Type. A hundred generated apps of a few lines each took 95 KB of it together,
because what programs share packs away; an app's own code costs about a third of its size.

## Pictures in an app

An app that shows pixels of its own (a canvas, a photo, a page's pictures) keeps them in the desktop's sheet of pictures. It lists
`uses apps/files.p apps/pic.p apps/viewer.p` and the right `px`:

```
sl = pix_new(win, w, h)             a white picture of w x h for this window: its slot, 0 when the sheet is full
im = static VIMG                    pixel x y of it is im.u32[pix_at(sl) + y * PIX_W + x], 0xRRGGBB
pix_touch(sl, y0, y1)               rows y0 up to y1 have changed
pix_part(sl, x0 << 32 | y0, x1 << 32 | y1)    the same for a box: far quicker for small changes
pix_draw(sl, x, y, w << 16 | h, sx << 32 | sy, zoom)    paint it into a box, from its pixel sx sy on, at zoom percent (nearest pixel)
pix_free(sl)                        not needed when the window closes
rc = pic_open(ino)                  work out a picture file: PNG, JPEG, 24-bit BMP, NeOS raw; 0 when fine, size in pic_get(PC_OW), pic_get(PC_OH)
sl = pix_keep(win)                  ... and make it a slot of its own; or pix_take(sl) to put it into a slot the app has
n = pnw_png(pix_at(sl), w, h)       the picture as a PNG file: n bytes in PNWO (uses apps/pngz.p apps/picw.p)
n = pnz_file(f, im, at, PIX_W | w << 32 | h << 48)    the picture at im.u32[at ..] written into file f a piece at a time (apps/pngz.p, 240 KB of memory)
```

The sheet's 8 MB are not part of the image's own memory: the desktop takes them at the first picture, or at start-up when there is a
graphics card (`shell/picmem.p`, `tools/picmem.py`). When they cannot be had `pix_new` answers 0.

A picture file is averaged down to 640 x 480. A program that reads picture files needs `room VD <bytes>` for the file and
`room AMEM <bytes>` for JPEG (2 bytes for each pixel of the file); `room VIMG <bytes>` keeps less than the whole sheet in the program
(8192 bytes a row). `pkg/paint` and `pkg/photos` are the worked examples; `tests/test_paint.py` and `tests/test_photos.py` drive them
in the simulator, `tests/test_os_pictures.py` in the booted system.

**Screenshots** are the desktop's own (`shell/snip.p`, `docs/WINDOWS.md`): no program is given a right to read the screen. They go to the
Paste History only. Save on the card that follows puts a PNG in `/home/neo/Pictures/Screenshots` ("Screenshot.png",
"Screenshot 2.png" ..., `shell/shot.p`); the bell then says for twenty seconds that it was saved, or that it could not be, and its line
opens the picture.

**A picture as the background.** Setting 40 (`S_WALLPIC`) names a picture file; `wall_set(ino)` and `wall_off()` set and clear it
(a program needs the right to read files, and the file must lie in what it was given). The desktop (`shell/wallpic.p`) shows the
part of the picture with the screen's shape, from its middle, at the screen's size: larger pictures are averaged down, in several
passes over the file so that the full 1920 x 1080 is kept, smaller ones are enlarged smoothly. It is worked out once into the
memory the theme paints its own background in, so it costs no memory of its own, and only on the desktop: sign-in and lock keep
the theme. Setting 41 keeps what the file's path adds up to, because files get new numbers at every start.
A file that is gone or damaged leaves the theme's background. `tests/test_wallpic.py` compares it with Pillow,
`tests/test_shot.py` drives it and saving a screenshot in the simulator.

**The held pointer.** `drag_area(id, x, y, w, h)` in the draw handler makes a place that follows the pointer while the button is held.
The click handler then gets `hit & 4095 == id` and `hit >> 12`: 1 where the button went down, 2 for each move, 3 where it came up.
Elsewhere `hit >> 12` is 0, as before.

## Writing one of the desktop's own apps

The twenty apps the desktop itself names (`apps/sdk.p`) are older than the folders and are dispatched by hand. A new app does not go
here. An app is four handlers in `apps/<name>.p` (compact P-Type, lowered by `p op` in `tools/build_apps.sh`; the order is in `apps/PARTS`):

```
<app>_draw  win x y w h     draw into the frame; register click regions while drawing
<app>_click win hit x y     a click landed on region `hit` (0 = background); x y are screen coordinates
<app>_key   win c mods      the focused window got a key (ASCII, `LN_CHAR` + the Unicode number for any other letter, 8 backspace, 13 enter, 27 esc, arrows 200 left, 201 right, 202 up, 203 down; mods 1 super, 2 alt, 4 ctrl)
<app>_tick  win             once per shell tick
```

plus `<app>_init win` on open, one line per entry point in `apps/apps.p` (P-Type has no function pointers yet, see PTYPE-NEEDS 22), an id in `apps/sdk.p`, a name in `tools/gentext.py`, and strings in `apps/strings.txt`.

State lives in 128 cells per window (`as_get win k` / `as_set win k v`) or in the app's own `static` buffers. Cells 126 and 127 are not an app's to use: the simulator counts painting there. Settings are shared (`set_get S_...`).

**Widgets** (all in `apps/sdk.p`, all themed light or dark with the accent colour): `appcard`, `btn` / `btns`, `key_btn`, `toggle`, `slider`, `tfield`, `bar`, `sep`, `row_bg`, `file_icon`, text helpers `dk` (app string), `dt` (buffer), `dtf` (cut to width), `dsc`/`dkc` (centred), `dsr`/`dkr` (right aligned), `dnum`. Each widget registers its click region with `hit id x y w h`; the shell gives your `_click` the region id, so a click and a key press are the same event for most apps.

**P-Type notes.** Calls take 6 argument slots, so widgets read the frame buffer from `static FB`, take the current window from `cw()`, and pack extras (`pk radius colour opacity`, `fit width colour`); `hot_set` and `kind_set` are one-shot flags for the next button.


## Text and letters

Text is UTF-8 everywhere: in files, on the clipboard, in every field. NeOS's own words also hold 16 signs in one byte each (128 to 143, `apps/gentexts.py`);
no letter of UTF-8 begins with one of these, so `dt` and `dtw` (`tbuf` in `boot/gfx.p`) tell them apart. The fonts hold Latin letters with marks up to
U+017F and the signs in `LETTERS` of `tools/mkassets.py`; 1,377 emoji stand between them as pictures of 20 or 28 pixels. Anything else is drawn as `?`.

- A field keeps its bytes in a buffer and its length in a cell, and hands every key to `n = ln_edit(b, n, cap, c)` (`apps/line.p`), a password to `ln_secret`.
  It is drawn with `tfield`, `sfield` or `field_text`. The caret, the selection, Ctrl+A, C, X and V, Shift and Ctrl with the arrows come with that.
- Code that cuts text goes from letter to letter: `u8_on` and `u8_back` step over one, `u8_whole` moves a cut between two, `u8_fit` shortens to a size.
- With letters of one width (`F_MONO`) an emoji takes two places: `mono_w` counts places, `mono_at` finds the byte at one.
- The faces of documents (`type/tt.p`) are asked for UTF-8 with `TT_U8` in the use of the face. Writer keeps a byte a letter (Windows-1252), so it has
  the pound, the euro and the marks of western Europe, and no emoji.
- A password stays in the letters every keyboard has, because NeBoot asks for it too.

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
  not cut to another length. `afs_put` replaces it whole. (A program's `afs_put` of 1 MB or
  more, or onto such a file with more than 128 KB, empties the file first: if the drive is full, the old contents are gone.)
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

## Copy and paste

The clipboard holds one thing in up to two forms (`apps/sdk.p`; a program has the same calls). Every app that reads text finds text there.

| What | First form | Second form | How an app puts it there |
|---|---|---|---|
| Text | the text | Rich Text with its style, up to 16 KB | `clip_set(text)`, then `clip_form(0, rtf, colour and app)` |
| A picture | none | a PNG or JPEG file in the desktop's store (`shell/clippic.p`), up to 16 MB in all | `pic_copy` (`apps/viewer.p`), or `clip_pic_open`, `clip_pic_put`, `clip_pic_end` |
| Files | their names | each folder and the names in it | `files_hold` (`apps/files.p`) |

`clip_kind()` says which it is: 0 text, 1 a picture, 2 files. `clip_rich()` brings the second form into `CLIPR`; `pic_clip()` works the picture out.

| App | Copies | Takes |
|---|---|---|
| Writer | text with its style, a picture | the same, and picture files; after styled text a small choice: keep its style (Ctrl+K), match this document (Ctrl+M), plain text (Ctrl+T) |
| Photos, Image Viewer, Paint | the picture | Photos and Paint: a picture |
| Files | files | files; a picture becomes `Picture.png` |
| every line of text | text | text; of files their names |

**Dragging to another window** is the same with the mouse: an app that has text or a picture under the held pointer copies it and calls `carry_clip(win)`. Where
it is let go the desktop presses, so that the caret is there, and sends Ctrl+V. Text can go over every line of text (the pointer is the text one). An app that
takes pictures says where with `carry_area(..., 8)`; with 24 it takes everything and its click handler hears where the pointer is on the way (phase 4, and 5 when
it has left). Inside one window nothing is moved this way. `tests/test_drag.py` checks it.

**Lines of text** that are chosen with the held button: `drag_rows(id, n, x, y, w, h)` beside the `hit` of each line (Notes and the Text Editor).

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

## Organise

Several files chosen in Files, or a whole folder, are put into folders: from the right button, the File menu or the pane. First Files shows
the folders as they would be. Nothing moves before **Move**, and one Undo brings every file back and takes the new folders away again.

- `apps/organise.p` decides which files belong together: by subject (names that share a word, pictures without one together), by kind, or by the month
  that a name says (NeOS keeps no date of a file yet). It opens no file and asks no language model, so the same names always give the same folders.
  What it is not sure about stays. A folder is never moved.
- `apps/sorting.p` is the preview. A file can be carried to another folder of it, or chosen and put there with a press on the folder. The
  field takes a few plain sentences: `by kind`, `only pictures`, `leave letters`, `put trip in Holiday`. The words it knows are the lines `SO_Q...`
  of `apps/strings.txt`; what it cannot make out it says, and changes nothing.
- `fop_sort` in `apps/fileop.p` moves the files, in the desktop. It looks at every file again, makes the folders, and does all of it or nothing.
  Its undo entry `FU_NEST` is a folder made for the files of the same change: Undo removes it when it is empty and leaves it when
  something else has been put into it.

Both files are only in Files (and in the simulator); every other program that brings `files.p` gets `apps/sorting_none.p`. Up to 2,048 files and 24 folders at a time.
`python3 tests/test_organise.py` checks who belongs together, `python3 tests/test_sorting.py` every way through the preview by where the files
are afterwards (`--many` with 1,000 files), and `tests/test_os_sorting.py` does it in the booted system and reads the drive.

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
| **Files** | Places sidebar, sorted listing, back/up, new folder/file, rename, copy/paste, cut and paste to move, delete, undo, several files at once (Ctrl or Shift with a click, Shift with an arrow, Ctrl+A), Zip, keyboard, open in Editor or Images, drive usage; a search through names and what is inside files; carrying files with the mouse; long copies, moves and deletes show their progress in a window (all below) | Tabs and several windows (`docs/TABS.md`). Missing: thumbnails of pictures |
| **Settings** | Home and 14 places in the list at the left, 101 pages, 600 settings: everything NeOS is meant to have. What works today is live, what another app or panel does opens there, and the rest is greyed out and says what it waits for. Search from any letter; "Show what is still coming" on Home hides what waits. See below | Real effects: brightness, screen size, night light, theme, light or dark, colour, corners, sound glow, reduce motion, high contrast, clock format, auto-lock, erase rule, both passwords, recovery key, the online AI service |
| **Text Editor** | Documents up to 256 KiB, line numbers, mouse and arrow caret, selection, clipboard, undo (up to 32 steps in 1 MiB), Ctrl+S, Ctrl+F find, Ctrl+H replace one or all, Ctrl+G go to a line, Wrap (long lines fold at a space; without it they slide sideways with the caret), Home, New, Save as | Tabs for several documents (`docs/TABS.md`). Missing: syntax colours, End and Page keys (the keyboard does not pass them on yet) |
| **Terminal** | neosh with ls, cd, cat, echo > and >>, mkdir, touch, rm -r, cp, mv, tree, ps, kill, agent, open, edit, view, calc, history, lock, restart, poweroff; history, Tab completion; the wheel, Page Up and Page Down go back through the last 120 lines; `help`, `help <command>` and `help all`; tiles with Super+T; tabs, two side by side, a classic view and styles (see below) | Missing: pipes, scripts, environment, real processes (needs the kernel's ring 3) |
| **Calculator** | Four modes (Ctrl+1 to Ctrl+4). Standard: fixed point with 4 decimals, checked overflow and divide by zero, percent, negate, history. Scientific: sin, cos, tan and their inverses in degrees or radians, ln, log, e^x, 10^x, powers, roots, factorial, remainder, brackets four deep. Programmer: whole 64-bit numbers in hex, decimal, octal and binary; and, or, xor, not, shifts. Converter: 70 units of length, mass, temperature, area, volume, speed, time, data, energy and pressure | Missing: graphs, currency (it needs rates from the network), more than 4 decimals outside the converter. No floating point is used: the series run in whole numbers scaled by 10^9 |
| **Image Viewer** | PNG, JPEG (baseline and progressive, turned the way the camera says), 24-bit `.bmp` and `.nim`; larger pictures are averaged down to 640 x 480; fit and 25 to 800 % zoom, previous and next in the folder; quarter turns (Turn left, Turn right, keys L and R), Crop to a box pulled on the picture (C), a slideshow of the folder every three seconds (Space), and Save a copy (Ctrl+S), which writes what is shown as a PNG beside the file (`tests/test_viewer.py`) | Missing: full resolution when zoomed; a copy has the 640 x 480 the Viewer works at |
| **P-Type Studio** | The five screens of P-Type's own Studio: a map of both compilers, the change on its way with its proof, functions from source to machine code, speed against C by version, every experiment. Arrows, Enter and presses | It shows the P-Type of `apps/studio.txt`; `python3 tools/genstudio.py refresh` asks the P-Type next door again. It changes nothing |
| **Paint** (`pkg/paint`) | Pencil, brush, eraser, line, box, oval (outline or filled), fill, colour picker; 28 colours, four widths; undo and its undo; zoom 50 to 800 %; opens PNG, JPEG, BMP and NeOS raw; saves PNG into Pictures | Missing: text, selection and moving parts, canvases larger than 640 x 480, more than one step of undo, a colour of your own |
| **Photos** (`pkg/photos`) | The pictures of the Pictures folder as small pictures, a page at a time; folders in Pictures as albums; one picture large, previous and next; slideshow; delete (asks first); on to Paint; Wallpaper makes the picture the desktop's background, and pressed again gives the theme's back | Missing: by date, search, favourites, editing in place, pictures from other folders |
| **Task Manager** | Overview on cards you arrange, Processes, Performance, Services, Agents, Circuits, History, Recordings and Options; records the performance for up to an hour and reports what was slow and why. See "Task Manager" below | Missing: rights of each process, network for each app (the kernel does not count it), what starts with NeOS |
| **Notes** | Notes of up to 32,000 characters kept as text files in Documents/Notes; lists to tick (`[ ] ` and `[x] ` lines, Ctrl+L, a click on the box); folders (the folders inside Notes: step through, name a new one, move a note) | Missing: pictures, tables, search across notes |
| **Calendar** | A month at a time, events on a day, events that come round every day, week, month or year (`2026-12-23+w what`), what is coming up in the next eight weeks, Remind me (the event goes into Reminders too) | Missing: invitations, online calendars, a week and a day view. The reminder sounds whether Reminders is open or not |
| **Clock** (`pkg/clock`) | World clock (32 cities with their summer time rules, a home city), alarms (once, daily, weekdays, weekends), a timer, a stopwatch with laps | Alarms and the timer ring with the Clock closed too: the Clock keeps the day of a once-only alarm and the end of a running timer in its file, and the desktop reads that file and puts what is due in the bell (`shell/due.p`). An alarm put off with "In 5 minutes" comes back only if the Clock stays open; a timer does not outlive a restart |
| **Sticky Notes** (`pkg/stickies`) | A board of up to 24 notes in six colours, kept in Documents/Sticky notes.txt | The notes live in the app's window, not on the desktop itself |
| **Theme Maker** (`pkg/thememaker`) | Six main colours for the whole of NeOS, how windows and their buttons look, themes as files to keep, send and open ([LOOK.md](LOOK.md), "Themes") | Colours only: pictures, sounds and pointers come later |
| **Reminders** (`pkg/reminders`) | Lists of your own, a day, a time, a priority and a way to come round again for each; Today, Scheduled, All and Done; a banner and the system's sound when one is due | With its window closed the desktop says so instead: the chime, and a note in the bell that opens Reminders (`shell/due.p`) |
| **Contacts** (`pkg/contacts`) | Up to 150 people with phone, email, organisation, address, birthday and a note; search, favourites; kept as vCard 3.0 in Documents/Contacts.vcf | Parts of an imported card that the app does not show are not kept when it writes the file again |
| **Dictionary** (`pkg/dictionary`) | 1,500 common English words with their meanings from WordNet 3.0, found as you type; words of your own in Documents/My words.txt | A full dictionary needs a data file on the drive that programs can read: data inside a program costs about three times its size |
| **Writer** | Styled documents on A4 or Letter pages: 12 typefaces and the user's own, size, bold, italic, underline, strike, 16 colours, four alignments, lists, pictures, spacing, indents, undo and redo, find, zoom; saved as Rich Text, which Word, WordPad and Pages open | Missing: tables, headers, spelling, printing |
| **Sheets** | 26 columns by 400 rows, formulas with 24 functions, number, money and percent formats, fill, sort, column widths, undo and redo, bar, line and pie charts; saved as CSV | Missing: formats in the file, several sheets, .xlsx |
| **Slides** | Up to 60 slides in four layouts and six themes, points one step in, notes for the speaker, undo and redo, a show that fills the window; saved as Markdown | Missing: pictures, transitions, .pptx |
| **PDF Reader** | Opens, zooms, searches every page, and signs: a typed name is drawn where the user clicks and saved in a copy, with the original untouched inside it | Pictures are shown as grey boxes; letters are drawn in NeOS's own typefaces; files with a password and files over 4 MB are refused |
| **Fonts** | Every typeface in its own letters, the user's own words in it, all characters; add and remove TrueType files | Missing: OpenType outlines (.otf) |
| **Music** (`pkg/music`) | WAV, FLAC, MP3, Ogg Vorbis and AAC (`.m4a`) from the folder it stands in, as a list; play and pause, next and previous, a jump of 5 s, the bar to seek, volume, repeat and shuffle, the level as it plays; Files opens sound files with it | Missing: tags and covers, playlists that are kept, an equaliser, Opus |
| **Video** (`pkg/video`) | Films in MP4 files (H.264 with AAC sound: `.mp4`, `.m4v`, `.mov`) and MPEG-1 films (docs/MEDIA.md), fitted to the window; play and pause, a jump of 5 s, the bar to seek, volume; sound and pictures keep together by the sound's clock, and on a machine too slow pictures are left out and their detail is lowered before the sound breaks | Missing: H.265, AV1, `.mkv`, subtitles, full screen without the bars |
| **Recorder** (`pkg/recorder`) | Records the microphone or line in as a WAV file into `Music`, voice (one channel) or music (two); the level while it records; its recordings as a list to play, with Delete that asks first | Up to 16 MiB a recording. Missing: cutting, other formats |

[OFFICE.md](OFFICE.md) says how Writer, Sheets, Slides, PDF Reader and Fonts work and what they share; [MEDIA.md](MEDIA.md) says what Music, Video and Recorder read.

## Task Manager

`apps/taskmgr.p` is the frame: the list of pages at the left (small pictures alone in a narrow window), Options, Agents and Circuits.
`apps/tmpages.p` draws the other pages and keeps the layout, `apps/tmrec.p` is the recorder's page, its report and the comparison of two.
`apps/perf.p` asks for the readings and writes numbers as words; `apps/perfsay.p` is one measurement as picture, colour, number and words, for
the Task Manager, the System Monitor (`res_draw` in `apps/panels.p`) and the desktop's own parts (`shell/perfbar.p`). As a program it is
`prog/taskmgr.p` with `prog/ptasks.p` for the questions to the desktop.

- **A number is measured or a dash stands there.** Shares are of the whole computer and add up to the processor's number. What belongs to no
  app is listed under NeOS, the performance monitor's own work too.
- **Layout.** Which columns, in which order, which cards, where and how large, and the page it opens with are in
  `Documents/Performance/Task Manager layout.txt`, a line of numbers. Every number is brought into bounds when it is read; a file that makes
  no sense gives the layout NeOS comes with.
- **The recorder** runs in the monitor, not in the app: closing the Task Manager does not end it. After 30 minutes a card on the desktop asks
  whether to go on, and after an hour it stops by itself. The record is in memory until then; a restart loses it.
- **The report** is `Documents/Performance/Recording <day> <time>.txt`: words that a person or an agent can read, then the numbers that open
  it again. A moment is listed when pictures came late, the processor was nearly busy, memory was nearly full, a service started again, a
  program ended with an error, or the person marked it. Each reason says how sure it is: measured, best guess (two things at the same time), not known.
  It holds names of apps and numbers, never a page address, a file name or what was typed.
- **On the desktop** (`shell/perfbar.p`): the processor in the top bar and a strip with four numbers, both off until Options switches them on
  (`S_PERF`), and a red time while a recording runs. The Task Manager has no right over settings; `prf_do` 5 and 6 reach only these switches.

`tests/test_taskmgr.py` runs all of it in seconds with made-up readings (`tests/taskfake.py`, `tests/perffake.p`).

## What the Task Manager reads

The performance monitor (`docs/PERFORMANCE.md` says how it measures) has two calls, and an image without one is built with `apps/perf_none.p`, whose answers are empty; then the pages show
what the desktop knows by itself. `PRF=<file> tools/build_apps.sh` names the file that is built in instead. A program reaches them with
`d_prf` and `d_prf_do` (right `sy`).

`prf_get(k, a, o)` fills `o` with u64 words, little end first, at most 4032 bytes, and returns bytes (0: nothing). `prf_do(op, a)` acts.
Shares: tenths of a percent of the whole machine (one full core of 8 is 125). -1: not measured, never shown as 0. Rates: a second.

### k 0, now (32 words)

0 version, 1 | 1 number of this reading | 2 seconds since the start | 3 cores found | 4 cores in use | 5 MHz | 6 busy share
7 switches | 8 interrupts | 9 system calls | 10 page faults
11 memory in all, KiB | 12 taken | 13 kernel | 14 desktop | 15 programs | 16 file cache or -1
17 drive read, bytes | 18 written | 19 busy share of time, tenths of a percent | 20 average answer, microseconds
21 network down, bytes | 22 up
23 pictures drawn in the last second | 24 average time, microseconds | 25 of it drawing | 26 putting together | 27 sending
28 pixels changed, tenths of a percent of the screen | 29 pictures over 16.7 ms in the last minute | 30 slowest in the last minute, microseconds
31 1 when a graphics card draws

### k 1, cores

A word for each core found: its own busy share in tenths of a percent of that core, -1 not in use.

### k 2, processes

Word 0 rows (at most 31). Then 16 words a row:
0 kind (TKK_ of apps/tasks.p: 0 system, 1 window inside the desktop, 2 program, 3 agent) | 1 pid, or -1 | 2 generation | 3 window or 0
4 app, agent, or for kind 0: 0 desktop, 1 network, 2 files, 3 sound, 4 USB, 5 kernel, 6 drive, 7 the language model | 5 share | 6 KiB | 7 wake-ups | 8 system calls
9 bytes asked of files, read and written | 10 second it started | 11 processor time since then, ms | 12 ms its oldest event has waited
13 drawing time for a picture, microseconds | 14 state (0 minimised or asleep, 1 running, 2 waits for the user, 3 ended) | 15 free

### k 3, series: a = which | range << 8

which: 0 busy, 1 memory taken (tenths of a percent), 2 down, 3 up, 4 read, 5 written, 6 pictures, 7 picture time (microseconds), 16 + n core n
range: 0 the last 60 seconds, 1 the last 10 minutes, 2 the last hour. 60 words, oldest first; -1 before the first reading.

### k 4, pictures

Word 0 how many (at most 64), then 4 words each, oldest first: drawing, putting together, sending (microseconds), window that drew longest.

### k 5, events: a = the number of the last one known, 0 for all that are kept

Word 0 rows (at most 31), 1 how many were lost. Then 8 words a row, oldest first:
0 number | 1 second | 2 kind: 1 process began, 2 ended, 3 service restarted, 4 slow picture, 5 window to the front, 6 opened, 7 closed,
8 agent began, 9 agent ended, 10 marked by the user | 3 and 4 kind and app as words 0 and 4 of a process | 5 value (ms, or exit code)
6 and 7: for 2, processor ms and highest KiB; for 4, drawing and putting together in microseconds

### k 6, recorder (8 words)

0 state: 0 none, 1 running, 2 finished | 1 readings so far | 2 bytes | 3 events lost | 4 slow moments | 5 its own share | 6 second it began | 7 groups

### k 7, the record from byte a: a stream of u32 words

Header of 16: magic 0x50524631, version 1, groups, readings, second it began, cores, memory KiB, its own share, events lost, rest 0.
Then pieces, each `tag | words << 8` and its words:
1 a reading: second since it began, busy, memory KiB, read, written, down, up, pictures, the slowest picture in microseconds, late pictures, switches,
  interrupts, system calls, faults
2 a process that was not idle in that reading: kind | app << 8 | pid << 16 | generation << 24, share, KiB, wake-ups, system calls, file bytes, draw microseconds
3 an event: as k 5, words 1 to 7, second since it began
Not measured is 0 in the record; the groups in its head say what was asked for. A name is not in it: kind and app say it (the Task Manager knows the words).

### `prf_do(op, a)`

1 start, a = groups: 1 processor, 2 memory, 4 files and drive, 8 network, 16 pictures, 32 services, 64 agents, 128 kernel counters. 0 done,
-12 not enough memory, -16 one is running | 2 stop | 3 mark this moment | 4 drop a finished one

5 and 6 never reach the monitor: the desktop answers them (`ud_prf_do` in `shell/deskcalls.p`). 5: what stands on the desktop, 1 the processor
in the top bar, 2 the strip. 6: the lines taken out of the System Monitor, a bit each.

## The Terminal

Its window holds tabs (`docs/TABS.md`), and each of them one terminal or two side by side.

| Do | Result |
|---|---|
| The button with two halves, or Ctrl+Shift+D | A second terminal at the right, in the same folder. The line between them is dragged; the cross above a half closes it |
| Alt+Left, Alt+Right, or a press | The half that has the keys. Its name is darker and only it has a caret |
| The palette button, or *Styles* in the View menu | The page of styles |

The page of styles changes every Terminal at once, as you look at it: the new view or the classic one, the size of the letters, how much the
ground lets through, the cursor (each view has its own) and the colours. The first style follows the theme. A style that is picked stays
when the theme changes. *Change colours* makes a copy to work on; it says when a colour cannot be read on the ground; *Save as my style*
keeps it, up to four.

All of it is in `Interface/terminal.txt` in the home folder, in plain lines that can be written by hand, copied and carried to another
computer:

| Line | Value |
|---|---|
| `style` | 0 the theme's, 1 to 7 built in, 8 to 11 your own |
| `classic` | 0 or 1 |
| `text_size` | 0 to 3: 13, 15, 18, 22 pixels |
| `see_through` | 0 to 40, in percent |
| `cursor`, `cursor_classic` | 0 a line, 1 a block, 2 an underline |
| `own1_background` and so on to `own4_...`, `draft_...` | `0xRRGGBB`. After the style's name: `background`, `text`, `quiet`, `folders`, `commands`, `errors`, `accent`, `bar`, `field` |

A line that means nothing is passed over, and a colour that is missing is one that can be read on the background. `apps/termlook.p` reads
and writes the file, `apps/termwin.p` is the window with its halves and its page, `apps/terminal.p` one terminal. A command that takes
long (`pc`, `import`, `export`) goes on in a tab that is not shown, and its tab gets a point when it is done.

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
