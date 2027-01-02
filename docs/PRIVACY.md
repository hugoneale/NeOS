# Privacy mode

One press covers what is private on the screen, so that you can show someone else something. The button is an eye at the top left, next
to the pencil that edits the desktop; **Super+Shift+P** does the same. While it is on, the button is filled and says "Privacy on".

## What it covers

| Right-click on the button | What is covered |
|---|---|
| Messages | Who wrote and what, behind the bell. "New message" and the time stay |
| File names, photos and documents | Names in Files and everywhere else, pictures, and the whole window of apps that show a document |
| Calendar, notes and contacts | The words of events, notes, reminders and contacts. Days and times stay |
| Copied text and search results | The list of what was copied; files among the results of a search |
| Web pages, chats and other programs | The whole window: the Browser, the Terminal, programs in the sealed box, and every app that does not say what it shows |

Each line can be switched off. Passwords are always dots, with privacy mode or without. A window that is covered whole has the button
**Show this window**: it takes the cover off that window alone, until it is closed, covered again in the list, or privacy mode is
switched off. The choice is kept over a restart, so a computer that was shut down with it on starts with it on.

## The rule: NeOS's own words stay, everything else goes

Nothing looks for what is private: a list of names and patterns would always miss one. It is the other way round. While a window or
a part of the desktop is covered, only words out of NeOS's own catalogue (`apps/strings.txt`) are drawn, and short numbers, sizes and
times. All other words become a flat bar, and pictures a flat box. So an app that forgets something hides too much, never too little.

- **Before the picture, not after.** The cover is drawn in place of the words (`dt`, `dtf`, `dsc` and `dsr` in `apps/sdk.p`, `pix_draw` in
  `apps/viewer.p`). The letters never become pixels, so a screenshot, the small pictures of windows and whatever else takes the
  screen cannot have them either, and nothing can be made out of a blur.
- **Every bar is as wide as the next.** It says nothing about how long the words are, and neither does the typing bar, which stands
  behind it.
- **Programs have no say.** An app runs as a program of its own and sends a list of what to draw (`docs/PROGRAMS.md`). The desktop covers
  that list (`ua_draw` in `apps/prog.p`), so a program that is not told about privacy mode, or lies, is covered all the same.

**Screenshots** taken with privacy mode on have the covers in them. One that was taken before is covered wherever NeOS still shows it: on
the card in the corner, kept on top, and when it is drawn on. Each picture carries what was left to be seen when it was taken (`pm_mark`),
and is covered when that is more than now (`pm_hides`). Super+Shift+P while a screenshot is being chosen goes back to the desktop and covers it.

**When a program shows or records the screen**, NeOS asks first, and offers privacy mode as the first answer: [SHARE.md](SHARE.md).

What can still be seen: which apps are open, how many files there are and how large, on which days something is planned, how many lines
the preview of a text has, and what you type into the search of Start. A camera or a person beside you sees what you uncover.

## For an app

The line `private` in `pkg/<name>/app.txt` says what the app shows; apps of the desktop have theirs in `OWN_PRIV` in `tools/genapps.py`.

| | |
|---|---|
| `private open` | nothing of the user's: a game, the Calculator |
| `private words files` | words and pictures are covered one by one. The second word is the line of the list it belongs to: `messages`, `files`, `own`, `copied` or `other` |
| `private whole files` | the window is covered whole. For anything with long text, whose shape alone would say something |
| no line | `private whole other` |

Draw NeOS's own words with `dk`, `dkc`, `dkr` and `btn`. Words from the catalogue that were put together by hand and are drawn with `dt` need
`was = pm_raw(1)` before and `pm_raw(was)` after, or `dtfk`. Never do that with anything the user or the network wrote. A program can cover
a part more strictly with the kinds 26 (a box that hides what is behind it, up to kind 27) of its list.

## Files

`apps/priv.p` the setting, the button, the list, the cover of a window · `apps/sdk.p` the cover of words · `apps/prog.p` the cover of a
program's list · `shell/tiles.p`, `notes.p`, `clips.p`, `find.p`, `tabrow.p`, `tip.p`, `carry.p` each switch the cover on around what they draw
(`pm_cover(pm_kind(...))`) · `shell/snip.p`, `snipcard.p`, `snipmark.p` the pictures of the screen (`pm_hides`).

The setting is `S_PRIV` (5): 4096, so that a value from before counts as off, 1 when on, and 1 << kind for each kind that stays uncovered.

## Tests

- `tests/test_privacy.py`, the leak test, in the simulator: the same steps with two different sets of private content, in some twenty
  places. With privacy mode on the two pictures must be the same to the last pixel; with it off they must differ. Then the button,
  the list, the shortcut and "Show this window". **A new place that shows something of the user's needs a line there.**
- `tests/test_privacy_os.py`: the same for apps that run as programs in the booted system, and that the choice outlives a restart.
