# Games

What NeOS gives a game today, and what it does not. The plan beyond this page (3D, Vulkan, games made for Windows) is a document of
its own; nothing of it is built. **Every game on this page draws with the processor.** There is no 3D interface for programs yet.

A game is an app in a folder ([APPS.md](APPS.md)) with three rights: `px` a picture, `sn` sound, `gm` the whole screen, controllers and a call for every picture. It runs outside
the kernel like any program ([PROGRAMS.md](PROGRAMS.md)). `pkg/lantern` is a small one, written to be read.

## The picture

```
sl = pix_new(win, 640, 360)     a place in the desktop's sheet of pictures (apps/pic.p)
r  = pix_fast(sl)               this is the picture the game plays in
...paint: static VIMG, pixel x y is im.u32[pix_at(sl) + y * PIX_W + x], 0xRRGGBB...
pix_touch(sl, 0, 360)           hand it over
```

`pix_draw` shows it in the window. For a slot that was given to `pix_fast`, `pix_touch` goes through system call 54: the kernel copies
the rows from the program's memory straight into the sheet, at most 64 KiB a call. Without it each 4 KB costs a request to the
desktop. This part needs `px` alone, so a film player can use it too. No memory is shared, so nothing has to be taken apart when a program dies. A game has one such picture; the sheet is
2048 x 1024, so one of 1280 x 720 fits, or several of 640 x 360 (which is a third of 1920 x 1080, so it fills that screen exactly).

`<prefix>_frame(win)` is called once for each round of the desktop, as soon as the game has dealt with everything else. Time is
`game_ticks()`, hundredths of a second: how many have passed says how far to move. While it plays, a game's window is drawn anew only
when something else than time and keys has happened.

There is no second copy of a picture. When a game is still writing while the desktop paints, the screen can show the top of one
picture and the bottom of another.

## The whole screen

`scr_full(1)` fills the screen with that picture, as large as it goes, black beside it; `scr_full(0)` goes back. It is the desktop's to give:

- Only the window in front gets it, with nothing of the desktop open over it.
- **The desktop keeps the Windows key, Alt+Tab and the controller's middle button**, whatever the game does. A line at the top says so
  for four seconds each time. It also ends when the game closes or dies, when another window comes forward, and at the lock.
- Nothing else is painted meanwhile and nothing of the desktop can be pressed.

## Controllers, keys and the pointer

`how = game_in(b)` fills 160 bytes: for each of four controllers what it is (0: nobody), its state (the layout is at the top of
`kernel/pad.p`) and how often it has changed; words 12 to 15 the keys that are down, a bit for each scan code (set 1; from 128 on those with 0xe0
before them); 16 and 17 the pointer in the picture and 18 its buttons, full screen only. It answers 0 not in front, 1 in front, 3 full screen.

**A game behind another window reads zeros**, so it cannot listen to what is typed elsewhere. The kernel checks this (system call 55),
by what the desktop says is in front. Keys also come as events (`<prefix>_key`); use those for menus and `game_in` for playing.
Which controllers are read is in [USB.md](USB.md). There is no vibration and no locked pointer for looking around yet.

## Sound

`gsnd_open(rate)`, `gsnd_due()`, `gsnd_put(b, n)`: one stream of the sound service with little delay ([AUDIO.md](AUDIO.md)). The game
makes as many frames as are due each round. About 60 ms lie between the game and the speaker; the usual stream has 150 or more.

## Tests

- `tests/test_games.py`: Lantern in the simulator: arrows, full screen and every way out of it.
- `tests/test_games_image.py`: the same as a program in the booted system, with a made-up controller, held keys and a sound card.
- `user/game.p`, in the kernel's own tests: rows land where they should and nowhere else; wrong rows, addresses and rights are refused;
  controllers and keys are heard only in front.
- `tests/test_pads.py`, `tests/test_pcm.py`: controllers and sound by themselves.

**None of this has run on a real PC or with a real controller.** In QEMU without hardware help Lantern fills the screen about 27 times a second.
