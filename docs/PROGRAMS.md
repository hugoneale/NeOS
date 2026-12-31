# Programs outside the kernel

A program is a file on the sealed drive (`/apps/<name>`). It runs in ring 3 in its own address space, sees no address of the kernel or the
desktop, and may do only what it was given. When it dies, its window says so and offers to open it again, a report goes to `/home/neo/Reports`, and
nothing else stops.

Twelve apps run this way: Calculator, Audio Mixer, Disk Utility, P-Type Studio, Calendar, Notes, Text Editor, Files, Task Manager, Image Viewer,
Settings and the Terminal. Each agent's task runs in a process too ([AGENTS.md](AGENTS.md)). Still inside the desktop: VEGA's chat and the
system panels (Hive, resources, devices, personalise, control). The browser is being written as a program from its first line.

## Writing one

List it in `prog/PROGS`: its name, the app whose windows it fills, its rights, the folder its file rights hold for, how often it wants
to hear that time has passed, and its sources. A program is built from the same source as the app inside the desktop
(`apps/<name>.p` on `apps/sdk.p`), followed by `prog/sdk.p`, which replaces what the desktop does itself (drawing, settings, files,
other windows) by drawing-list entries and calls to the desktop, then `prog/rt.p` (the loop) and `prog/<name>.p` (`app_init`, `app_key`,
`app_click`, `app_draw`, and if it wants them `app_tick`, `app_open`, `app_may_close`, `app_leave`, `app_unsaved`). Where two files
define the same name the last one wins (`tools/prog_pick.py`). `tools/build_progs.sh` compiles it with `target user`; the system file carries
all programs packed behind its code (`tools/addprogs.py`: code and programs share the room below the image's statics, and the build says how
much is left) and writes them to `/apps` at start-up when a file differs.

A new app is not listed in `prog/PROGS`: it has a folder in `pkg/`, and its line and its `app_init`, `app_key` and the others are made
from that ([APPS.md](APPS.md), "Adding an app"). `prog/PROGS` holds the programs of the desktop's own apps.

The strings of `apps/strings.txt` keep their numbers in every program, but a program carries only the text of the groups its sources name (a group
is what stands before the first `_` or the number at the end), so count from one string to another only within a group.

The simulator and the installer still build the apps into one program, from the same sources.

## System calls (`int 0x80`)

| Number | Call | Answer |
|---|---|---|
| 0 to 7 | see [KERNEL.md](KERNEL.md) | |
| 8 | `win_open(w << 16 \| h, title, len)` | -13 when it may not have a window |
| 9 | `win_draw(list, bytes)` | what the window shows from now on, at most 64 KiB |
| 10 | `event(ptr, 32, wait)` | 1 and four words, or 0 |
| 11 | `text_w(font, text, len)` | width in pixels |
| 12 | `open(path, len, how)` | handle 0 to 3; how: 1 read, 2 write, 3 both; -13 for a file it was not given |
| 13, 14 | `read` / `write(h, ptr, len, off)` | bytes, at most 4096 a call |
| 15 | `size(h)` | bytes |
| 16 | `args(ptr, len)` | the words it was started with |
| 17 | `link(path, len)` | an end (0 to 3) of a new link to the program that answers to `/run/<name>`; -13 without permission, -2 when nobody does |
| 18 | `send(l, ptr, len, wait)` | 0; -11 when eight messages wait on the other side already |
| 19 | `recv(l, ptr, len, wait)` | bytes; -11 when there is none, -22 when the buffer is too short (the message stays) |
| 20 | `unlink(l)` | 0 |
| 21 | `desk(op, ptr, len)` | ask the desktop, see below; 64 to 4096 bytes |
| 30 to 36 | a device for a service | see [SERVICES.md](SERVICES.md); -13 for a program that was given none |

Events are: 1 size (w, h), 2 key (code, modifiers), 3 click (region, x, y), 4 the window is closing, 5 tick (time has passed, or the
settings, the look, the focus or the minute changed, or a file is to be opened), 6 about a link (its end, what,
pid of who made it; what: 1 a new link, 2 there is mail, 4 the other side has gone), 8 the user wants to close the window: a program with
unsaved work may answer `d_stay` and say why in its window; one that says nothing is closed after a moment. A program told to close has one
second to end by itself. Files are given by path when it starts, at most four; a path that ends in `/` gives everything below it.

## Asking the desktop (system call 21)

A program has no settings, no file tree, no other windows and no agents of its own. It asks the desktop for them, by number, and the
desktop checks each request against the rights the program was started with (`prog/PROGS`), every number against its range and every
file against the folder the program was given. What is refused answers 0. The request is 64 bytes of numbers (words 0 to 5 the
arguments, 6 the room for an answer, 7 the bytes sent) and then up to 4032 bytes either way. Both ends are generated from one table,
`prog/desk.txt`, by `tools/gendesk.py`: the stubs a program calls under the name the app's source already uses, and the desktop's
`ud_call`, which does the checks and then calls the desktop's own function (`shell/deskcalls.p`). New lines go at the end of the table,
because a program on a drive calls by number.

A program that works with files keeps a copy of the names, sizes and places of the files in its folder and looks things up there with
the desktop's own code (`apps/vfs.p`). File contents and every change go through the desktop.

The desktop answers requests in bursts: while a program keeps asking it is answered at once, for at most three ticks of a round. After
a key or a click has been handed to a program the desktop waits one tick for its first request, and it takes the program's new drawing in
the same round, so what was typed shows at once. A window keeps at most 128 events that its program has not fetched yet.

When a program starts, the desktop writes `u1` and a letter on the debug console: `a` for the first line of `prog/PROGS`, `b` for the
second and so on. Tests wait for that mark (`started` in `tests/test_programs.py`, `Q.terminal` in `tests/qemu_driver.py`).

## The Terminal

The Terminal is the one program with the right `tm`, the system's commands: lock, sleep, restart and shut down, `fetch`, looking for an
update, ending a service or taking a driver out (for testing), tying the drive to the TPM, and making a program or an agent's process
fail. For each of them the desktop lets one value through and nothing else (`ud_sys_set` in `shell/deskcalls.p`); rule 7's test holds
that only this program can ask for `fetch` (`tests/test_rules.py`). `look`, `devices` and `chat` are the desktop's own: the program
sends the line that was typed and the folder it was typed in, the desktop runs it and hands back the lines to print (`d_term_sys`).
`crash this` makes the Terminal's own program fail, which is how its test shows that the window offers to open it again and that
nothing else stops.

| Number | Call | Right |
|---|---|---|
| 0 | the state a program draws from: its window, the settings, the colours of the look, the clock | none |
| 1 | `d_ss_put(i<63, i)` | change settings |
| 2 | `sys_set(i<64, i)` | system |
| 3 | `d_dirty(i)` | none |
| 4 | `d_stay()` | none |
| 5 | `d_gget(i<64)` | none |
| 6 | `app_name(i<NAPPS, o)` | none |
| 7 | `d_vn_part(i<2148, o)` | read files |
| 8 | `d_vset(n, i, i)` | change files |
| 9 | `vfs_make(n, s, i)` | change files |
| 10 | `d_afs_read(n, i, o, i)` | read files |
| 11 | `d_afs_write(n, i, s, i)` | change files |
| 12 | `d_afs_put(n, s, i)` | change files |
| 13 | `d_put_part(i, s)` | change files |
| 14 | `d_put_end(n, i)` | change files |
| 15 | `vfs_trunc(n, i)` | change files |
| 16 | `vfs_remove(n)` | change files |
| 17 | `afs_rename(n, s)` | change files |
| 18 | `vfs_touch(n)` | change files |
| 19 | `vfs_move(n, n, s)` | change files |
| 20 | `vfs_copy(n, n, s)` | change files |
| 21 | `d_wget(i<16, i<16)` | system |
| 22 | `d_wm_close(i<16)` | system |
| 23 | `wm_find(i<NAPPS)` | open apps |
| 24 | `wm_open(i<NAPPS)` | open apps |
| 25 | `wm_raise(i<16)` | open apps |
| 26 | `wm_restore(i<16)` | open apps |
| 27 | `app_open_file(i<NAPPS, n)` | open apps |
| 28 | `launch(i<NAPPS)` | open apps |
| 29 | `d_clip_set(i<16384, s)` | none |
| 30 | `d_clip_get(i<16384, o)` | none |
| 31 | `d_as_peek(i<16, i<128)` | system |
| 32 | `agx_have()` | agents |
| 33 | `agx_ask_default(i<5)` | agents |
| 34 | `agx_thinking()` | agents |
| 35 | `agx_how()` | agents |
| 36 | `agx_chosen(o)` | agents |
| 37 | `agx_chosen_arg()` | agents |
| 38 | `agx_by_model()` | agents |
| 39 | `agx_by_script()` | agents |
| 40 | `agx_count()` | agents |
| 41 | `agx_name(i<5, o)` | agents |
| 42 | `agx_state(i<5)` | agents |
| 43 | `agx_mandate(i<5)` | agents |
| 44 | `agx_done(i<5)` | agents |
| 45 | `agx_pending()` | agents |
| 46 | `agx_approve(i<2)` | agents |
| 47 | `agx_report(o, i)` | agents |
| 48 | `agx_ledger()` | agents |
| 49 | `agx_verify()` | agents |
| 50 | `d_pic_put(i<1228800, s)` | show a picture |
| 51 | `theme_set(i<8)` | change settings |
| 52 | `theme_undo()` | change settings |
| 53 | `theme_can_undo()` | none |
| 54 | `mo_speed_set(i<13)` | change settings |
| 55 | `d_acct_name(o)` | none |
| 56 | `acct_change(s, i<41, i<41)` | account and drive |
| 57 | `acct_erase(s)` | account and drive |
| 58 | `drive_pw_change(s, i<41, i<41)` | account and drive |
| 59 | `drive_rk_change(i<2, s, i<41)` | account and drive |
| 60 | `nesr_take()` | account and drive |
| 61 | `rk_take(o)` | account and drive |
| 62 | `wipe_set(i<3)` | account and drive |
| 63 | `wipe_tell()` | account and drive |
| 64 | `ag_me()` | an agent's process |
| 65 | `ag_step(i<3)` | an agent's process |
| 66 | `ag_tool(i, i, i)` | an agent's process |
| 67 | `ag_end(i)` | an agent's process |
| 68 | `d_sysx(i<64)` | none |
| 69 | `power_do(i<4)` | the system's commands |
| 70 | `web_ask(s)` | the system's commands |
| 71 | `web_code()` | the system's commands |
| 72 | `web_text(o)` | the system's commands |
| 73 | `ua_crash(i<16)` | the system's commands |
| 74 | `agx_fault(i<5)` | the system's commands |
| 75 | `agx_run(i<5)` | agents |
| 76 | `agx_last()` | agents |
| 77 | `agx_proc_last()` | agents |
| 78 | `d_term_sys(i<3, n, s, o)` | looks, devices and chats |
| 79 | `d_app_names(o)` | none |
| 80 | `d_wins(o)` | system |
| 81 | `d_app_part(i<NAPPS, o)` | none |
| 82 | `d_pix_new(i<2049, i<1025)` | show a picture |
| 83 | `d_pix_put(i<64, i, s)` | show a picture |
| 84 | `d_pix_free(i<64)` | show a picture |
| 85 | `d_pix_box(i<64, i, i<2049, s)` | show a picture |
| 86 | `wall_set(n)` | read files |
| 87 | `wall_off()` | read files |
| 88 | `page_ask(s)` | ask for pages |
| 89 | `page_state()` | ask for pages |
| 90 | `page_size()` | ask for pages |
| 91 | `page_part(i, o)` | ask for pages |
| 92 | `page_first(o)` | ask for pages |
| 93 | `page_keep(i, i)` | ask for pages |
| 94 | `page_save(s, o)` | ask for pages |
| 95 | `page_add(i, s)` | ask for pages |
| 96 | `page_shelf(i, i, o)` | ask for pages |
| 97 | `page_shelve(i, i, s)` | ask for pages |
| 98 | `page_shelved(i)` | ask for pages |

## The Browser

The Browser is the one program with the right `nw`, to ask for pages; besides it only `px`, to show a picture, and no folder: no files, no settings,
no other windows, no agents. A page is written by strangers, so the code that reads it sits where a fault in it reaches nothing of the
user's. The program hands the desktop one address (`page_ask`); the desktop lets through an https address of visible ASCII and nothing
else, the network thread fetches it with the certificate checked (`webp_round` in `boot/web.p`), and the program reads the answer in
pieces (`page_state`, `page_size`, `page_part`). One request at a time. `page_first` hands it, once, what the person typed into the
app drawer's web row. A file from the web is saved by the desktop, not by the program: `page_keep` says which bytes of the
answer belong to it, `page_save` writes them into Downloads as a new file, under a name the desktop cleans, once for each key or click
the person gave the Browser's window. What the engine shows and what it leaves out is in
[BROWSER.md](BROWSER.md).

## Messages between programs

Two programs share no memory. They talk over a link: messages of 1 to 256 bytes, in order, at most eight waiting on each side. The shell
decides who may link to whom, like it does for files: `usrv_grant` with right 8 lets a program answer to a name, with right 4 link to it.
When one side ends, however that happens, the other reads what was sent before and then gets -32. The kernel's part is `kernel/umsg.p`;
`user/mserv.p` and `user/mcli.p` show both sides. The first real user is the network service ([SERVICES.md](SERVICES.md)): it answers to `/run/net`, and the kernel has an end of its own to ask it (`kl_link`). No program is given the right to link to it yet.

## The drawing list

Entries of five 8-byte words, each followed by its text filled up to a whole word. Positions count from the window's corner.

| Word | Holds |
|---|---|
| 0 | kind, text bytes << 16, extra << 32 |
| 1, 2 | x, y |
| 3 | w << 16 \| h, or a width |
| 4 | colour, opacity << 32, radius << 48; for text: colour, alignment << 32 (0 left, 1 centred, 2 ends at x) |

Kinds: 2 rectangle, 3 text (extra: font), 4 line, 5 key (extra: region, look << 16), 6 clickable place, 7 button, 8 small icon,
9 icon, 10 app tile, 11 caret area, 12 slider, 13 switch, 14 icon at a size, 15 icon with a label, 16 the NeOS mark, 17 a picture the
program handed over (`d_pic_put`), 18 a file's icon, 19 the user's portrait, 28 a piece of one of the program's own pictures
(extra: slot, zoom percent << 8; word 4: the picture's pixel at the corner of the box, x << 32 | y), 29 an area that follows the
held pointer (extra: region).
Fonts: 1 body, 2 small, 3 row title, 4 fixed width, 5 heading, 6 button, 7 title, 8 word, 9 tiny, 10 fixed width large, 11 large
heading, 12 and 13 subtitles.
Colours: `0xRRGGBB`, or `0x1000000 + n` for one of the theme: 1 ink, 2 muted, 3 accent, 4 line, 5 card, 6 accent as text.

**Pictures.** The desktop keeps one sheet of 2048 x 1024 pixels for the pictures of all windows (`apps/pic.p`); the graphics card reads
the same sheet as one texture. A program with the right `px` asks for a slot of any size in it (`d_pix_new`, white at first), sends
pixels as `0x00RRGGBB` words into the slot's own rows (`d_pix_put`) or into a box of it (`d_pix_box`), and names the slot in entry 28.
The desktop checks the slot's owner, the size and every offset; a window's slots go back when it closes or its program dies. An app
does none of this by hand: `pix_new`, `pix_touch`, `pix_part` and `pix_draw` are the same inside the desktop and in a program
([APPS.md](APPS.md), "Pictures in an app"). A program's memory for its statics is taken when it starts: one that reads picture files says
in its `app.txt` how much it needs (`room`), and less is quicker to start and leaves room for others.

The desktop checks every entry and paints it with the ordinary SDK (`apps/prog.p`), so a theme or a faster renderer reaches programs without
rebuilding them. A list cannot paint outside its window's content, over the title bar, or claim more than 200 clickable places.

## Reports

The format is shared with services and the kernel: [REPORTS.md](REPORTS.md). `/home/neo/Reports/<program>-<n>.txt`, the last eight for each program: what happened in words, the time, the exception and its address,
the last system call and the registers. `crash <window id>` in the Terminal makes one on purpose.
