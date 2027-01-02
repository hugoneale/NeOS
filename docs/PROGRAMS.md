# Programs outside the kernel

A program is a file on the sealed drive (`/apps/<name>`). It runs in ring 3 in its own address space, sees no address of the kernel or the
desktop, and may do only what it was given. When it dies, its window says so and offers to open it again, a report goes to `/home/neo/Reports`, and
nothing else stops.

Nineteen windows run this way. Thirteen are apps: Calculator, Audio Mixer, Disk Utility, P-Type Studio, Calendar, Notes, Text Editor, Files, Task Manager, Image Viewer, Settings, the Terminal and Program Check ([WINAPPS.md](WINAPPS.md)). Six are the system panels: Quick settings, Jepa Kernel, Personalise, System Monitor, Devices, and the Hive with the conversations with VEGA and the agents (below). Each agent's task runs in a process too ([AGENTS.md](AGENTS.md)), and so does P-Type's compiler (below). Still inside the desktop: the old browser, whose successor is being written as a program from its first line, and the desktop's own windows, such as the one of a long file job.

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
| 22 | `lend(op \| buffer << 8, ptr, len, off)` | large pieces of files, see below |
| 54, 55 | a game's picture; its controllers and held keys | see [GAMES.md](GAMES.md); -13 without the right `px` (54) or `gm` (55) |
| 56 | the picture of the screen the person lets it see | see [SHARE.md](SHARE.md); -13 without the right `se`, or without the person's yes |
| 30 to 36 | a device for a service | see [SERVICES.md](SERVICES.md); -13 for a program that was given none |

Events are: 10 a new round of the desktop (a game only), 1 size (w, h), 2 key (code, modifiers), 3 click (region, x, y), 4 the window is closing, 5 tick (time has passed, or the
settings, the look, the focus or the minute changed, or a file is to be opened), 6 about a link (its end, what,
pid of who made it; what: 1 a new link, 2 there is mail, 4 the other side has gone), 8 the user wants to close the window: a program with
unsaved work may answer `d_stay` and say why in its window; one that says nothing is closed after a moment; 9 show (a number): the
desktop asks the program to show one part of itself, as when VEGA is asked for and the Hive is to open on the conversation with VEGA
(`app_show`; a program without it hears nothing); 10 the right button (what was hit, -1 for the menu key, -2 to -4 for the File, Edit and View menus of the top bar): the program lists what can be done
there (`app_right`) and hands the list over with `d_ctx`. It may name keys, its own controls and Paste, never a deed of the desktop, and the
menu shows only as the answer to a right button of the user in the window in front (`ctx_take` in `shell/ctx.p`). A program without a list gets the menu of its
window; 11 files are picked up from an area (its id) and 12 files were let go over one (its id, modifiers), see "Carrying files with the mouse"
in [APPS.md](APPS.md). A program with long work of its own does a slice of it in `app_work`, called before each wait, and answers 1 while there is more:
then it does not wait. A program told to close has one second to end by itself. Files are given by path when it starts, at most four; a path that ends in `/` gives everything below it.

## Large files (system call 22)

A request to the desktop carries 4 KiB. Anything larger goes through a buffer of 128 KiB that the kernel lends (`kernel/lend.p`): seven
for all programs, three at most for one. The desktop checks the file as always and has the buffer filled by a thread
(`shell/bigread.p`); the program copies the bytes out itself, without waiting for the desktop. `afs_read` and `afs_write` do this by
themselves for more than 4032 bytes, and take the old way when no buffer is free. A player reads ahead:

```
s = ra_ask(file, off, n)     n bytes, at most 131072: a number, or -1 when it cannot be asked for now
r = ra_got(s)                -11 not there yet, 0 the end of the file, more: so many bytes came, -2 the file has gone, -5 a read error
r = ra_wait(s)               the same, waiting for it
n = ra_take(s, at, dst)      bytes of it from its byte `at` on, as many as dst takes
ra_drop(s)                   done with it, or not wanted any more (the person jumped to another place)
```

A file that changes while it is read is not reported: `vget(file, V_VER)` tells after `env_load`. A buffer is its holder's alone, other
programs are answered -9, and it is given back when the program ends. In QEMU without KVM 8 MiB read at about 300 KB a second and
written at about 150 (one request at a time: about 30).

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

## The Sealed Box

The Sealed Box (`prog/box.p`) is the one program with the right `bx`: it may make memory a guest runs in and hand the processor to it (system
calls 40 and 41, [KERNEL.md](KERNEL.md)), because the guest is a Windows program. For that it gives up what other programs have: it
reads no folder but the one the user gave exactly this Windows program (`apps/perm.p`; at most 8 MiB in 200 files), has no clipboard and does not learn the account's name. It gets the bytes of one file, the one Program Check was asked to
run, once and from front to back, and never one from Quarantine. See [WINAPPS.md](WINAPPS.md).

## The Terminal

The Terminal is the one program with the right `tm`, the system's commands: lock, sleep, restart and shut down, `fetch`, looking for an
update, ending a service or taking a driver out (for testing), tying the drive to the TPM, and making a program or an agent's process
fail. For each of them the desktop lets one value through and nothing else (`ud_sys_set` in `shell/deskcalls.p`); rule 7's test holds
that only this program can ask for `fetch` (`tests/test_rules.py`). `look`, `devices` and `chat` are the desktop's own: the program
sends the line that was typed and the folder it was typed in, the desktop runs it and hands back the lines to print (`d_term_sys`).
With the same right its commands ([COMMANDS.md](COMMANDS.md)) read what the kernel knows about the PC (`mc_facts`: processor, network,
devices, drives; `shell/machine.p`), take random bytes (`mc_random`) and put one question to the network, a name's address or a ping
(`mc_net_ask`, `boot/netask.p`). `dark`, `volume`, `bright`, `night` and `setting` change settings with the right `st`.
`crash this` makes the Terminal's own program fail, which is how its test shows that the window offers to open it again and that
nothing else stops.

| Number | Call | Right |
|---|---|---|
| 0 | the state a program draws from: its window, the settings, the colours of the look, the clock | none |
| 1 | `d_ss_put(i<63, i)` | change settings |
| 2 | `sys_set(i<64, i)` | system |
| 3 | `d_dirty(i)` | none |
| 4 | `d_stay()` | none |
| 5 | `d_gget(i<64)`, only reads | none |
| 6 | `app_name(i<NAPPS, o)`, only reads | none |
| 7 | `d_vn_part(i<8292, o)` | read files |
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
| 21 | `d_wget(i<16, i<16)`, only reads | system |
| 22 | `d_wm_close(i<16)` | system |
| 23 | `wm_find(i<NAPPS)`, only reads | open apps |
| 24 | `wm_open(i<NAPPS)` | open apps |
| 25 | `wm_raise(i<16)` | open apps |
| 26 | `wm_restore(i<16)` | open apps |
| 27 | `app_open_file(i<NAPPS, n)` | open apps |
| 28 | `launch(i<NAPPS)` | open apps |
| 29 | `d_clip_set(i<16384, s)` | none |
| 30 | `d_clip_get(i<16384, o)` | none |
| 31 | `d_as_peek(i<16, i<128)`, only reads | system |
| 32 | `agx_have()`, only reads | agents or see the agents |
| 33 | `agx_ask_default(i<5)` | agents |
| 34 | `agx_thinking()`, only reads | agents or see the agents |
| 35 | `agx_how()`, only reads | agents or see the agents |
| 36 | `agx_chosen(o)`, only reads | agents or see the agents |
| 37 | `agx_chosen_arg()`, only reads | agents or see the agents |
| 38 | `agx_by_model()`, only reads | agents or see the agents |
| 39 | `agx_by_script()`, only reads | agents or see the agents |
| 40 | `agx_count()`, only reads | agents or see the agents |
| 41 | `agx_name(i<5, o)`, only reads | agents or see the agents |
| 42 | `agx_state(i<5)`, only reads | agents or see the agents |
| 43 | `agx_mandate(i<5)`, only reads | agents or see the agents |
| 44 | `agx_done(i<5)`, only reads | agents or see the agents |
| 45 | `agx_pending()`, only reads | agents or see the agents |
| 46 | `agx_approve(i<2)` | agents |
| 47 | `agx_report(o, i)` | agents or see the agents |
| 48 | `agx_ledger()`, only reads | agents or see the agents |
| 49 | `agx_verify()`, only reads | agents or see the agents |
| 50 | `d_pic_put(i<1228800, s)` | show a picture |
| 51 | `theme_set(i<8)` | change settings |
| 52 | `theme_undo()` | change settings |
| 53 | `theme_can_undo()`, only reads | none |
| 54 | `mo_speed_set(i<13)` | change settings |
| 55 | `d_acct_name(o)`, only reads | none |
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
| 68 | `d_lc_col(i<4, i, i)`, only reads | none |
| 69 | `d_lc_put(i<65, i)` | change settings |
| 70 | `d_fop_busy()`, only reads | read files |
| 71 | `d_fop_copy(n, n, s)` | change files |
| 72 | `d_fop_move(i<8, n, n, s)` | change files |
| 73 | `d_fop_delete(i<8, n)` | change files |
| 74 | `d_sysx(i<64)`, only reads | none |
| 75 | `power_do(i<4)` | the system's commands |
| 76 | `web_ask(s)` | the system's commands |
| 77 | `web_code()` | the system's commands |
| 78 | `web_text(o)` | the system's commands |
| 79 | `ua_crash(i<16)` | the system's commands |
| 80 | `agx_fault(i<5)` | the system's commands |
| 81 | `agx_run(i<5)` | agents |
| 82 | `agx_last()`, only reads | agents or see the agents |
| 83 | `agx_proc_last()`, only reads | agents or see the agents |
| 84 | `d_term_sys(i<3, n, s, o)` | looks, devices and chats |
| 85 | `d_app_names(o)` | none |
| 86 | `d_wins(o)` | system |
| 87 | `d_box_name(o)` | the box of a stranger's program |
| 88 | `d_box_args(o)` | the box of a stranger's program |
| 89 | `box_start(n, s)` | open apps |
| 90 | `d_box_size()` | the box of a stranger's program |
| 91 | `d_box_read(i, o)` | the box of a stranger's program |
| 92 | `d_box_done(i, i)` | the box of a stranger's program |
| 93 | `bp_get(n)` | open apps |
| 94 | `bp_set(n, i)` | open apps |
| 95 | `bp_dir(n, i<2)` | open apps |
| 96 | `d_many(s, o)` | none |
| 97 | `d_text(i<512, o)`, only reads | none |
| 98 | `pref_get(i<8)`, only reads | none |
| 99 | `toggle_pref(i<8)` | change settings |
| 100 | `settings_open(i<117)` | open apps |
| 101 | `pn_net()`, only reads | none |
| 102 | `rfx_get(i<6)`, only reads | none |
| 103 | `pers_try(i<64, i)` | change settings |
| 104 | `pers_named(i<16)` | change settings |
| 105 | `lk_undo()` | change settings |
| 106 | `lk_can_undo()`, only reads | none |
| 107 | `d_tasks(o)` | system |
| 108 | `dv_ready()`, only reads | looks, devices and chats |
| 109 | `dv_state()`, only reads | looks, devices and chats |
| 110 | `dv_code()`, only reads | looks, devices and chats |
| 111 | `dv_why()`, only reads | looks, devices and chats |
| 112 | `dv_left()`, only reads | looks, devices and chats |
| 113 | `dv_found()`, only reads | looks, devices and chats |
| 114 | `dv_found_name(i<8, o)`, only reads | looks, devices and chats |
| 115 | `dv_me(o)`, only reads | looks, devices and chats |
| 116 | `dv_count()`, only reads | looks, devices and chats |
| 117 | `dv_at(i<8)`, only reads | looks, devices and chats |
| 118 | `dv_name(i<8, o)`, only reads | looks, devices and chats |
| 119 | `dv_get(i<8, i<12)`, only reads | looks, devices and chats |
| 120 | `dv_offer()`, only reads | looks, devices and chats |
| 121 | `dev_talk(i<8, o)` | looks, devices and chats |
| 122 | `dv_show()` | looks, devices and chats |
| 123 | `dv_look()` | looks, devices and chats |
| 124 | `dv_stop()` | looks, devices and chats |
| 125 | `dv_pair(i<8)` | looks, devices and chats |
| 126 | `dv_answer(i<2)` | looks, devices and chats |
| 127 | `dv_take(i<2)` | looks, devices and chats |
| 128 | `dv_forget(i<8)` | looks, devices and chats |
| 129 | `dv_allow(i<8, i<2)` | looks, devices and chats |
| 130 | `dv_send_look(i<8)` | looks, devices and chats |
| 131 | `dv_send(i<8, s)` | looks, devices and chats |
| 132 | `agx_id(i<5)`, only reads | agents or see the agents |
| 133 | `agx_paused(i<5)`, only reads | agents or see the agents |
| 134 | `agx_pend_tool()`, only reads | agents or see the agents |
| 135 | `agx_led(i, i<8)`, only reads | agents or see the agents |
| 136 | `agent_mood(i<5)`, only reads | agents or see the agents |
| 137 | `agx_pause(i<5, i<2)` | agents |
| 138 | `agx_pause_all(i<2)` | agents |
| 139 | `vega_present()`, only reads | none |
| 140 | `ch_count()`, only reads | looks, devices and chats |
| 141 | `ch_file(i<24)`, only reads | looks, devices and chats |
| 142 | `ch_is(i)`, only reads | looks, devices and chats |
| 143 | `ch_who(i)`, only reads | looks, devices and chats |
| 144 | `ch_busy()`, only reads | looks, devices and chats |
| 145 | `ch_new(i<6)` | looks, devices and chats |
| 146 | `ch_send(i, s)` | looks, devices and chats |
| 147 | `ch_text(i, o)` | looks, devices and chats |
| 148 | `dv_share_state(i<8)`, only reads | looks, devices and chats |
| 149 | `dv_shared(i<8)`, only reads | looks, devices and chats |
| 150 | `dv_share(i<8, i<2)` | looks, devices and chats |
| 151 | `dv_revoke(i<8)` | looks, devices and chats |
| 152 | `agc_count()` | agents |
| 153 | `agc_name(i<16, o)` | agents |
| 154 | `agc_title(i<16, o)` | agents |
| 155 | `agc_steps(i<16)` | agents |
| 156 | `agc_step(i<16, i<16, i<4)` | agents |
| 157 | `agc_step_tool(i<16, i<16, o)` | agents |
| 158 | `agc_active()` | agents |
| 159 | `agc_state()` | agents |
| 160 | `agc_cursor()` | agents |
| 161 | `agc_step_state(i<16)` | agents |
| 162 | `agc_start(i<16)` | agents |
| 163 | `agc_ask(s)` | agents |
| 164 | `agc_asked()` | agents |
| 165 | `agc_best()` | agents |
| 166 | `agc_second()` | agents |
| 167 | `agc_pick1(i<17)` | agents |
| 168 | `agc_stop()` | agents |
| 169 | `agc_report(o, i, i)` | agents |
| 170 | `agc_report_len()` | agents |
| 171 | `agc_jobs()` | agents |
| 172 | `agc_routed(i<2)` | agents |
| 173 | `agc_model_calls()` | agents |
| 174 | `agst_forget()` | agents |
| 175 | `agst_state()` | agents |
| 176 | `agst_kept()` | agents |
| 177 | `agst_usage_tail(o, i)` | agents |
| 178 | `d_tr_saved(n)` | change files |
| 179 | `d_pc_read(i, o, i)` | none |
| 180 | `d_pc_write(i, s, i)` | none |
| 181 | `pcx_ask(n, n, i<2)` | the system's commands |
| 182 | `pcx_result(o)` | the system's commands |
| 183 | `pcx_bytes()` | the system's commands |
| 184 | `xf_ask(i<3, n)` | the system's commands |
| 185 | `xf_result()` | the system's commands |
| 186 | `d_app_part(i<NAPPS, o)` | none |
| 187 | `d_sheet_put(i, s)` | none |
| 188 | `d_pix_new(i<2049, i<1025)` | show a picture |
| 189 | `d_pix_put(i<64, i, s)` | show a picture |
| 190 | `d_pix_free(i<64)` | show a picture |
| 191 | `d_pix_box(i<64, i, i<2049, s)` | show a picture |
| 192 | `wall_set(n)` | read files |
| 193 | `wall_off()` | read files |
| 194 | `page_ask(s)` | ask for pages |
| 195 | `page_state()` | ask for pages |
| 196 | `page_size()` | ask for pages |
| 197 | `page_part(i, o)` | ask for pages |
| 198 | `page_first(o)` | ask for pages |
| 199 | `page_keep(i, i)` | ask for pages |
| 200 | `page_save(s, o)` | ask for pages |
| 201 | `page_add(i, s)` | ask for pages |
| 202 | `page_shelf(i, i, o)` | ask for pages |
| 203 | `page_shelve(i, i, s)` | ask for pages |
| 204 | `page_shelved(i)` | ask for pages |
| 205 | `page_random(o)` | ask for pages |
| 206 | `page_sites(i, o)` | ask for pages |
| 207 | `page_site(i, s)` | ask for pages |
| 208 | `stick_get(i<8, i<3)` | read a USB stick |
| 209 | `stick_ask(i<8, i, i)` | read a USB stick |
| 210 | `stick_state()` | read a USB stick |
| 211 | `stick_take(i<131072, o)` | read a USB stick |
| 212 | `stick_copy(i<8, n, s)` | read a USB stick |
| 213 | `d_lend_read(i<7, n, i, i)` | read files |
| 214 | `d_lend_write(i<7, n, i, i)` | change files |
| 215 | `d_fop_pick(i<8192, s)` | change files |
| 216 | `d_fop_batch(i<8, i<2049, n)` | change files |
| 217 | `files_push(i<3, n, n)` | change files |
| 218 | `files_can_undo()`, only reads | read files |
| 219 | `d_fl_undo()` | change files |
| 220 | `fop_note()`, only reads | read files |
| 221 | `d_fop_sort(i<2049, i<25, n)` | change files |
| 222 | `d_fop_zip(i<2049)` | change files |
| 223 | `fop_picked(i<8192, o)` | read files |
| 224 | `bridge_service()` | the online AI service |
| 225 | `bridge_service_set(i<4)` | the online AI service |
| 226 | `bridge_key_len(i<4)` | the online AI service |
| 227 | `bridge_key_set(i<4, s)` | the online AI service |
| 228 | `bridge_model(i<4, o)` | the online AI service |
| 229 | `bridge_model_set(i<4, s)` | the online AI service |
| 230 | `bridge_state()` | the online AI service |
| 231 | `bridge_text_len()` | the online AI service |
| 232 | `bridge_text(o, i, i)` | the online AI service |
| 233 | `bridge_host(i<4, o)` | the online AI service |
| 234 | `bridge_decide(i<2)` | the online AI service |
| 235 | `bridge_words(o)` | the online AI service |
| 236 | `d_pix_fast(i<64)` | show a picture |
| 237 | `d_scr_full(i<2)` | play full screen |
| 238 | `bkd_drive(i<8, i<5)`, only reads | backup drives |
| 239 | `bkd_dname(i<8, o)`, only reads | backup drives |
| 240 | `bkd_get(i<24)`, only reads | backup drives |
| 241 | `bkd_snap(i<1000, i<5)`, only reads | backup drives |
| 242 | `bkd_pass(s)` | backup drives |
| 243 | `bkd_arm(i<8)` | backup drives |
| 244 | `bkd_make(i<8, i)` | backup drives |
| 245 | `bkd_open(i<8)` | backup drives |
| 246 | `bkd_backup()` | backup drives |
| 247 | `bkd_stop()` | backup drives |
| 248 | `bkd_view(i<1000)` | backup drives |
| 249 | `bkd_restore(i<8193, i<4)` | backup drives |
| 250 | `bkd_auto(i<2)` | backup drives |
| 251 | `bkd_list(i<8193, i<8192, o)` | backup drives |
| 252 | `bkd_close()` | backup drives |
| 253 | `leave_ask(i<2)` | open apps |
| 254 | `d_ctx(s)` | none |
| 255 | `d_carry(n, i)` | change files |
| 256 | `tile_tell(i, i, i, s)` | none |
| 257 | `d_ts_say(i<32, i, s)` | none |
| 258 | `d_ts_on(i<32)` | none |
| 259 | `d_ts_new()` | none |
| 260 | `d_ts_gone(i<32)` | none |
| 261 | `d_ts_room(i<40, i)` | none |
| 262 | `d_ts_give(i<40, i, s)` | none |
| 263 | `d_ts_given(i<40, i)` | none |
| 264 | `d_ts_size(i<40)` | none |
| 265 | `d_ts_take(i<40, i, o)` | none |
| 266 | `d_ts_took(i<40)` | none |
| 267 | `d_ts_vert(i)` | none |
| 268 | `d_ts_site(i<32, s)` | none |
| 269 | `d_win_more()` | ask for pages |
| 270 | `mds_leave()` | open apps |
| 271 | `mds_play(i<NAPPS)` | open apps |
| 272 | `mds_info(i<400)` | open apps |
| 273 | `mds_bare(i<2)` | open apps |
| 274 | `d_ts_paper(i)` | none |
| 275 | `d_clip_form(i, i<16384, s)` | none |
| 276 | `d_clip_what()` | none |
| 277 | `d_clip_form_get(i<16384, o)` | none |
| 278 | `d_clip_pic_open(i, i)` | none |
| 279 | `d_clip_pic_put(s)` | none |
| 280 | `d_clip_pic_small(i<40960, s)` | none |
| 281 | `d_clip_pic_file(n)` | read files |
| 282 | `d_clip_pic_end()` | none |
| 283 | `d_clip_pic_wh()` | none |
| 284 | `d_clip_pic_len()` | none |
| 285 | `d_clip_pic_read(i, o)` | none |
| 286 | `d_clip_pic_into(n)` | change files |
| 287 | `d_carry_clip()` | none |
| 270 | `mds_leave()` | open apps |
| 271 | `mds_play(i<NAPPS)` | open apps |
| 272 | `mds_info(i<400)` | open apps |
| 273 | `mds_bare(i<2)` | open apps |
| 274 | `d_ts_paper(i)` | none |
| 275 | `mc_facts(i<4, i<4096, o)` | the system's commands |
| 276 | `mc_random(o)` | the system's commands |
| 277 | `mc_net_ask(i<3, s)` | the system's commands |
| 278 | `mc_net_got(o)` | the system's commands |
| 270 | `mds_leave()` | open apps |
| 271 | `mds_play(i<NAPPS)` | open apps |
| 272 | `mds_info(i<400)` | open apps |
| 273 | `mds_bare(i<2)` | open apps |
| 274 | `d_share_ask(i<2)` | see the screen, when the person agrees |
| 275 | `d_share_state()` | see the screen, when the person agrees |
| 276 | `d_share_next()` | see the screen, when the person agrees |
| 277 | `d_share_stop()` | see the screen, when the person agrees |

## The Browser

The Browser is the one program with the right `nw`, to ask for pages; besides it only `px`, to show a picture, and `sn`, to be heard, and no folder: no files, no settings,
no other windows, no agents. A page is written by strangers, so the code that reads it sits where a fault in it reaches nothing of the
user's. The program hands the desktop one address (`page_ask`); the desktop lets through an https address of visible ASCII and nothing
else, the network thread fetches it with the certificate checked (`webp_round` in `boot/web.p`), and the program reads the answer in
pieces (`page_state`, `page_size`, `page_part`). One request at a time. `page_first` hands it, once, what the person typed into the
search's web row. A file from the web is saved by the desktop, not by the program: `page_keep` says which bytes of the
answer belong to it, `page_save` writes them into Downloads as a new file, under a name the desktop cleans, once for each key or click
the person gave the Browser's window. For a page's scripts `page_add` also takes a method, single lines and a body of any bytes, and
`page_random` gives random bytes; the desktop refuses the lines that are the Browser's own to write. The program is larger than
P-Type allows one, so `tools/bigprog.py` builds it, and it asks the kernel for its scripts' memory and for more stack when it needs them
(system call 4096, `sys_room` in `kernel/proc.p`: only zeroed pages in its own data and below its own stack). What the engine shows and what it leaves out is in
[BROWSER.md](BROWSER.md).

## The compiler inside NeOS

P-Type's own compiler is one of the programs NeOS brings along (`/apps/pc`). It is `selfhost/pc.p` from the P-Type repository, the same
source the build machine compiles NeOS with; `tools/genpc.py` changes only how it reads and writes. In the Terminal:

```
pc hello.p hello.bin
```

compiles the source and puts the result in the second file. The compiler runs as a process of its own, with no window and no right. It
is started for one source and one result and can name no file: it asks the desktop for "the next piece of my source" and hands over
"a piece of my result" (calls `d_pc_read` and `d_pc_write`, `shell/pcrun.p`). A source with a mistake gets the compiler's own message, `pc: error E line N`,
and leaves no result; a compiler that fails or runs for five minutes is ended and the desktop carries on. The desktop does not wait
while it works.

NeOS compiles its own kernel this way, to the same bytes as the build machine: `tests/test_pc_inside.py` brings the kernel's source in,
compiles it inside NeOS, takes the result out and compares it with `build/neos.bin`. That takes about 18 seconds in the emulator;
the build machine needs a third of a second.

## The transfer drive

Files get into NeOS and out of it on a transfer drive: any second drive that begins with the heading `shell/xfer.p` describes.
`tools/xfer.py make DRIVE FILE...` makes one from up to seven files, `list` and `get` read one back. In the Terminal, `import` brings
its files into the folder you are in, and `export FILE` puts a file on it. Nothing is read from the drive unless you ask, only plain
names are taken (letters, digits, `.`, `-`, `_`), and a file that is already there is never replaced. The drive has to be one the disk
service drives (AHCI, NVMe, virtio, USB); a system that was started from an old IDE disk has no second drive to look at.

## The system panels

The six panels that stand at the right edge of the screen are programs like the apps, each with a line in `prog/PROGS`. They are built
from the source the desktop itself has for them (`apps/panels.p`), with `prog/panel.p` for what they share. A panel keeps nothing: what
it shows it reads from the desktop each time it draws, and what it changes it asks the desktop to change. So a panel that faults leaves
an "Open again" in its place, the desktop goes on, and the panel opened again shows what it showed before.

| Panel | Program | Rights | What it can do, and no more |
|---|---|---|---|
| Quick settings | `prog/ctl.p` | `st`, `op`, `av` | set the switches and the sliders it shows; open Settings, the Hive and System Monitor; lock, or open the power menu; see what the agents do |
| Jepa Kernel | `prog/jepa.p` | `av` | read what the agents are and did. It can change nothing |
| Personalise | `prog/pers.p` | `st`, `op` | set the accent and the look by its name |
| System Monitor | `prog/res.p` | `sy`, `op` | read the system's numbers and the list of what runs, and end a task |
| Devices | `prog/dev.p` | `nx`, `op` | see and pair devices, say what a paired one may do, and write to it |
| Hive | `prog/hive.p` | `ag`, `nx`, `op` | stop and free the agents, allow or refuse what one asks, and write in a conversation |

Three things were added for them:

- **A right to look and not to touch.** `av` lets a program read the agents' names, states and record. Where the table has `ag|av`
  either right is enough; every call that changes something about an agent names `ag` alone.
- **Only what is there.** A device is a row of the list and only the words of its record that are not its name or its keys can be
  read. A conversation is named by the number of its file, and only a number that is one of the conversations is taken. An entry of
  the agents' record has to exist. A line written to a device or into a conversation is at most 200 bytes. A program has no way to
  read the files behind any of these.
- **What only the desktop can draw.** The curves of the last minute, an agent's moving picture and the ring around an icon are
  entries of the drawing list (21, 23 and 22): the program says where, and the desktop, which has the readings and the pictures,
  draws them.

`crash <name>` in the Terminal makes the program of that window fail (`crash hive`, `crash devices`), as `crash this` does for the
Terminal itself. `tests/test_panels.py` opens every panel in the started system, uses it by clicks and keys alone, makes it fail and
opens it again: 48 checks. Devices is paired there with a second device that is another implementation of the protocol.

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
program handed over (`d_pic_put`), 18 a file's icon, 19 the user's portrait, 20 a rounded box that runs from one colour to another,
21 one of the curves of the system's last minute, 22 an icon in a ring, 23 an agent's picture (extra: which agent, its mood << 8),
36 a run of letters the program drew itself.
Numbers are given out in fours so that work going on side by side does not collide: 24 is what the mouse carries, 25 drawn art, 26 and 27 a part that privacy mode hides whole and its end (`docs/PRIVACY.md`), 28 to 31 belong to pictures (28 a piece of one of the program's own
pictures, extra: slot, zoom percent << 8, word 4: the picture's pixel at the corner of the box, x << 32 | y; 29 an area that follows
the held pointer, extra: region),
32 to 35 to the browser, 36 to 39 to documents, 40 to 43 to music and video. 51 to 53 are for Edit layout: where a button stands, and what was
laid out (`prog/lay.p`), sent only while the layout is being edited.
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

**Letters a program draws itself** (`apps/sheet.p`). A window may have a sheet: 512 KB of small pictures, one byte a pixel, which only it can
fill (`d_sheet_put(where, bytes)`). Entry 36 paints a run of them in one colour: words 1 and 2 are the corner of the box the run may paint
in and word 3 its size, word 4 holds the colour, then x + 32768 and y + 32768 from that corner at bits 24 and 40; the text is one 4-byte
record a letter, the picture's place / 8 in 17 bits and how far right of the pen in 15. A picture is 8 bytes (width, height, how far right
of the pen, how far above the line) and then its pixels. The desktop checks every record against the sheet. There are four sheets; a window
that gets none is told so and draws with the desktop's own fonts. `type/tt.p` does all of this for an app: `tt_text(face, size, place, words, colour)`.

## Reports

The format is shared with services and the kernel: [REPORTS.md](REPORTS.md). `/home/neo/Reports/<program>-<n>.txt`, the last eight for each program: what happened in words, the time, the exception and its address,
the last system call and the registers. `crash <window id>` in the Terminal makes one on purpose.
