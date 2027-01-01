# Games

Seven games come with NeOS, and one app that holds them together. Each is a folder in `pkg/` and a program of its own in the
image ([APPS.md](APPS.md), "Adding an app"). They share `games/kit.p`: the playing cards, chance, undo, and the scores.

| | |
|---|---|
| ![Solitaire](img/games-solitaire.png) | ![Spider](img/games-spider.png) |
| ![FreeCell](img/games-freecell.png) | ![Hearts](img/games-hearts.png) |
| ![Chess](img/games-chess.png) | ![Minesweeper](img/games-mines.png) |
| ![Mahjong](img/games-mahjong.png) | ![Games](img/games-library.png) |

## What each one does

| Game | Folder, number | Done | Not there yet |
|---|---|---|---|
| **Solitaire** | `pkg/solitaire`, 144 | Klondike: one or three cards from the stock, moving runs, a second press sends a card to the best place, hint, undo of 120 steps, Finish when every card lies open, score and time | The cards falling at the end; Vegas scoring |
| **Spider** | `pkg/spider`, 145 | One, two or four suits; runs of one suit move together and leave the table from king to ace; dealing from the stock, hint, undo, score | |
| **FreeCell** | `pkg/freecell`, 146 | Numbered deals and "Same deal"; several cards move at once as far as the free places allow; cards nobody needs go home by themselves; hint, undo | Choosing a deal by its number |
| **Hearts** | `pkg/hearts`, 147 | Four players, three of them the computer; passing left, right, across and not at all; hearts must be broken; the queen of spades; shooting the moon; to 100 points; hint | Playing with other people |
| **Chess** | `pkg/chess`, 148 | Every rule of the moves: castling, taking in passing, promotion, check, mate, stalemate, fifty moves, bare kings. The computer plays Black or White at three strengths, or two people share the board. Where a piece may go is shown; moves are written down; hint, undo | A draw by repeating a position three times; clocks; saving a game |
| **Minesweeper** | `pkg/mines`, 149 | 9 x 9 with 10 mines, 16 x 16 with 40, 30 x 16 with 99; the first press is never a mine and opens a space; marks; a press on a number whose mines are marked opens the rest; best time for each size | Question marks |
| **Mahjong** | `pkg/mahjong`, 150 | 144 tiles in the turtle; every heap is laid so that it can be cleared; hint, undo, and Shuffle when no pair is free | Other layouts |
| **Games** | `pkg/games`, 151 | Every game with what you played and won, your best time or score, and Play. What the machine is doing while you play, when it says | Friends; recording a clip of a game (NeOS cannot record its screen yet); games made for other systems (roadmap stage 9) |

The mode Games has a shell of its own for them, NeoGames, where they fill the screen and a controller works ([MODES.md](MODES.md)).

Every game is played with the mouse or with the keys alone: arrows move, Enter or Space takes, H gives a hint, U or Z takes a move
back, N starts again. The pictures on cards, pieces and tiles are drawn from shapes, like the icons, and are NeOS's own.

## Scores

A game keeps eight numbers as text, one a line, in `Documents/Games/<game>`: played, won, best time in seconds, highest score,
wins in a row, the longest such row, whether a game is open, and the day of the last game. The file is plain so that a person can
read it, copy it to another machine, or delete it to start over. A game may read and write in `Documents` and nowhere else; Games
only reads.

## For someone adding a game

- `uses games/kit.p` in `app.txt` gives `gm_card`, `gm_back`, `gm_slot` (a card is suit * 13 + rank, plus 64 face up), `gm_rand`
  and `gm_shuffle`, `gm_undo_push` / `gm_undo_pop` (a row of the window's cells, 120 steps), and `gm_begin`, `gm_win`, `gm_lose`
  for the score file. Give the game a number in `games/kit.p` (`GM_...`) and a card in `pkg/games`.
- Cards, tiles and fields grow with the table: `gm_fit(width, height, needed width, needed height)` chooses a size between that of a small
  window and two and a half times as much, and `gm_cw`, `gm_ch`, `gm_z` say what it is.
- A clock counts from a tick in one of the window's cells; call `gm_beat(win, cell)` in the game's tick, and it waits while the game is
  not in front in NeoGames.
- For NeoGames, add the game to the lists at the top of `pkg/modegames/a_data.p` and its picture to `gar_sign` in `shell/gameart.p`.
- Keep what the table looks like in the window's cells, so that a test can read it. The last two of the 128 cells, 126 and 127,
  are not an app's to use: the simulator counts painting there.
- An icon for a game is one of 100 to 107 in `shell/icons.p` (`icf_games`), on the rose tile.

## Tests

`python3 tests/test_games.py` plays every game in the simulator. It reads how the cards fell out of the window's cells, finds a
way to win with a small model of the rules in Python, and sends the presses to the real game, which has to agree: a deal of
Solitaire and one of FreeCell are won, all eight runs of a game of Spider leave the table, every safe field of Minesweeper is
opened, a hand of Hearts is played against the three others and its 26 points counted, a heap of Mahjong is cleared, and in Chess
a mate, both castlings, taking in passing, a promotion and the computer's answers are checked. Moves the rules forbid are tried
too. `python3 tests/test_games.py --image` boots the image and starts each game from Start as a program of its own.

# The base for games

The games above are apps like any other. This part is for a game that moves: what NeOS gives a game today, and what it does not. The plan beyond this page (3D, Vulkan, games made for Windows) is a document of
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

## Tests of the base

- `tests/test_lantern.py`: Lantern in the simulator: arrows, full screen and every way out of it.
- `tests/test_games_image.py`: the same as a program in the booted system, with a made-up controller, held keys and a sound card.
- `user/game.p`, in the kernel's own tests: rows land where they should and nowhere else; wrong rows, addresses and rights are refused;
  controllers and keys are heard only in front.
- `tests/test_pads.py`, `tests/test_pcm.py`: controllers and sound by themselves.

**None of this has run on a real PC or with a real controller.** In QEMU without hardware help Lantern fills the screen about 27 times a second.
