# Programs outside the kernel

A program is a file on the sealed drive (`/apps/<name>`). It runs in ring 3 in its own address space, sees no address of the kernel or the
desktop, and may do only what it was given. The Calculator is the first app built this way. When it dies, its window says so and offers to
open it again, a report goes to `/home/neo/Reports`, and nothing else stops.

## Writing one

List it in `prog/PROGS`. A program brings `app_init`, `app_size`, `app_key`, `app_click` and `app_draw`, uses the functions of
`prog/sdk.p` (the names of `apps/sdk.p`, so an app's source builds for either side), and gets its loop from `prog/rt.p`.
`tools/build_progs.sh` compiles it with `target user`; the image carries it and writes it to `/apps` at start-up when the file differs.

## System calls (`int 0x80`)

| Number | Call | Answer |
|---|---|---|
| 0 to 7 | see [KERNEL.md](KERNEL.md) | |
| 8 | `win_open(w << 16 \| h, title, len)` | -13 when it may not have a window |
| 9 | `win_draw(list, bytes)` | what the window shows from now on, at most 16 KiB |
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
| 30 to 36 | a device for a service | see [SERVICES.md](SERVICES.md); -13 for a program that was given none |

Events are: 1 size (w, h), 2 key (code, modifiers), 3 click (region, x, y), 4 the window is closing, 5 tick, 6 about a link (its end, what,
pid of who made it; what: 1 a new link, 2 there is mail, 4 the other side has gone). A program told to close has one
second to end by itself. Files are given by path when it starts, at most four; a path that ends in `/` gives everything below it.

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

Kinds: 2 rectangle, 3 text (extra: font), 4 line, 5 key (extra: region, look << 16), 6 clickable place, 7 button.
Fonts: 1 body, 2 small, 3 row title, 4 fixed width, 5 heading, 6 button, 7 title, 8 word, 9 tiny.
Colours: `0xRRGGBB`, or `0x1000000 + n` for one of the theme: 1 ink, 2 muted, 3 accent, 4 line, 5 card, 6 accent as text.

The desktop checks every entry and paints it with the ordinary SDK (`apps/prog.p`), so a theme or a faster renderer reaches programs without
rebuilding them. A list cannot paint outside its window's content, over the title bar, or claim more than 96 clickable places.

## Reports

The format is shared with services and the kernel: [REPORTS.md](REPORTS.md). `/home/neo/Reports/<program>-<n>.txt`, the last eight for each program: what happened in words, the time, the exception and its address,
the last system call and the registers. `crash <window id>` in the Terminal makes one on purpose.
