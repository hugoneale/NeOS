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
