# Modes

NeOS has five modes. Media, Project and Games are one shell each that covers the whole screen. The Tablet is the desktop itself with
another face: the same apps, still open, laid out for a finger.

| Mode | Shell | What it is for |
|---|---|---|
| Desktop | the desktop itself | windows, the bars, everything else |
| Tablet | `shell/tablet.p` | the same apps for a screen one touches: one on the whole screen, or two side by side |
| Media | `pkg/modemedia` (NeoMedia) | films, shows and music from the sofa, with the keys or a controller |
| Project | `pkg/modeai` | the agents and the work they do |
| Games | `pkg/modegames` (NeoGames) | your games, and one of them on the whole screen, for a controller |

The keeper of the modes is `shell/mode.p`. Its test is `tests/test_modes.py`, in the simulator.

## The switcher

The switcher is the logo in the top left corner, at the same place in every mode. It shows the mode in front.
Pressed, it hangs the five logos under it, with no words:

- a ring marks the mode in front,
- a green dot marks a mode that is kept ready, so going there is at once,
- a logo with neither starts its shell first.

A logo says its name, and which of the three it is, once the pointer has rested on it for two seconds.

From the keys: Super+Space opens the list, and in a mode the Super key alone does. Then the arrows or Tab and Enter choose,
1 to 5 go straight to a mode, Esc closes. Super+1 to 4 and Super+Tab were taken already (the screens and Task View).

On the desktop the corner used to hold the NeOS mark, which opened the system menu. That menu now opens from the name of the
app beside it, and from the right button on the corner as before.

## The Tablet

![The home page of the Tablet](img/tablet-home.png)

- **One app fills the screen**, its title in the top bar. Another one from the dock takes its place, and the first waits behind it with all
  it had.
- **Two side by side.** The middle button of an app gives a third of the screen away and asks for which app; press it again and the app has
  the whole screen. The handle between two moves the line to a third, the middle or two thirds, and near an edge the app there gives
  way. A third app from the dock takes the place of the one used last.
- **Home** is a page with every app, by name or by what it is for, with the time and the search. The wheel, the arrows and the dots turn its
  pages. Closing the last app leads here.
- **The dock** has large tiles with names: Home, the apps that are always there, what is open, and the keyboard.
- **The keyboard** takes the place of the dock, and the apps make room above it. It comes by itself with the search of the home page and goes
  with it. A key that is held types on.
- **Keys.** The Super key opens Home and goes back. Super with an arrow puts the app at that side, up gives it the whole screen, down puts it
  away.
- **Going back to the desktop** puts every window where it was, its size, its side and its screen. What was put away there stays away.

| What a press reaches | At 1920 by 1080 | At 1280 by 720 |
|---|---|---|
| A tile of the dock | 92 by 96 | 80 by 84 |
| A key of the keyboard | 106 by 62 | 106 by 50 |
| The handle | 32 wide | 32 wide |

`tab_on()` says whether the Tablet is in front. The desktop asks it where the two differ: what the bars take of the screen (`taskband`),
where a window stands (`tab_fit`), and that no window is dragged, sized or minimised by its edge here. Its tests are
`tests/test_tablet.py` in the simulator and `tests/test_os_tablet.py` in the booted system. It has been tried with a mouse only: NeOS
has no driver for a touch screen yet (planned for 0.23.0).

## Project

A project is a folder. Those in `/home/neo/Projects` are projects, and so is any other folder whose path is a line of
`Projects/Folders.txt` ("Start from a folder" writes it there; the folder itself is not moved or changed).

| On the screen | In the folder |
|---|---|
| a branch | a folder in the project, in the order they were made; at most eight show |
| a green leaf | a note: `.txt` or `.md` |
| an orange ring, or a white leaf with a tick | a line `- [ ] something` of any note, or `- [x]` when it is done |
| a blue leaf | any other file |
| what lies on the ground | files and tasks in the project's own folder |

Nothing else is kept. Ticking a task changes one letter of that note, a new task is a line at the end of `Tasks.txt`, and what another app
changes shows here within a second.

- **Home.** Say what you want to make. A word such as app, picture, letter or repair chooses a plan, or press one: folders with first
  tasks, all plain files you can change. Without one there is only the folder and your words as `About.txt`.
- **Plant and Board** show the same things. The line under the plant hides the leaves changed last, so one can watch it grow.
- **A branch** has its notes as paper, its tasks and its files. A note or file opens on the desktop, and the mode goes there with it
  (`mds_leave`); coming back, everything is as it was.
- **Ask VEGA** is the conversation VEGA has in the Hive. VEGA is not told about the project. An answer can be kept as a note.
- **The helpers** are the five agents, with the question that waits for a yes, and their one switch.

Its tests are `tests/test_projects.py` and the last part of `tests/test_hive.py`.

## NeoGames

![The home page of NeoGames](img/neogames-home.png)

- **Home** has the game played last as the large card, the next two beside it and the others below. **Library** has all of them by kind,
  by what is open now, and by letters: typing anywhere searches. **Scores** shows the files the games keep
  ([GAMES.md](GAMES.md), "Scores"); NeoGames only reads them. **Settings** has light or dark and the size of the pictures, kept as text in
  `Documents/Games/neogames`.
- Enter plays. Space, or a press with the mouse, opens the page of a game: what it is, your numbers, Play, and Play on the desktop.
- The pictures of the games are drawn from shapes by the desktop (`art` in `shell/gameart.p`), at whatever size is asked for.

### A game inside

A game is the same program and the same window as on the desktop. NeoGames asks for it (`mds_play`), and the keeper holds its window
(`shell/modegame.p`): it fills the screen under a bar that says which game it is.

| | Keys | Controller |
|---|---|---|
| The menu of the game | Super, or Menu in the bar | the middle button, or Start |
| Back to NeoGames, the game stays open | the bar, or the menu | the menu |
| The messages | Super+N, or "Notifications" in the menu | "Notifications" in the menu |
| The list of modes | Super+Space | from NeoGames, the middle button |
| Close the game | Alt+F4, or the menu | the menu |

- **Several games may be open at once.** One that is not in front stands still: it is not drawn and hears of no time, so its clock waits
  (`gm_beat` in `games/kit.p`). The same while its menu or the messages are open.
- "Play on the desktop" gives the window back to the desktop as it is, and a game that is open there already comes into NeoGames when it is
  played here. Nothing starts twice.
- A controller moves about as the arrow keys do, in NeoGames, its menus and the games that know only keys: the cross or left stick, A is
  Enter, B Esc, X a hint, Y takes a move back. A direction that is held goes on. A game that reads controllers itself (the right `gm`)
  gets everything but the middle button. On the desktop a controller does nothing.

Its tests are `tests/test_neogames.py` in the simulator and `tests/test_os_neogames.py` in the booted system. It has not been tried with a
real controller yet.

## Loading and unloading

A shell is in one of three states:

| State | What it costs | What it has |
|---|---|---|
| In front | drawn every frame, gets every key and press | everything |
| Kept ready | its memory, and nothing else: no frame, no tick, no key | all it had when it was left |
| Not loaded | nothing | nothing: it starts afresh |

- The desktop never unloads.
- At most two of the three shells stay loaded (`MDS_KEEP`). Going to the third lets the one used longest ago go.
- A shell is a window like any other inside (`wm_open`, `wm_close`), kept on a screen that never shows (`MDS_SCR`), so the
  desktop does not draw it, list it, give it the focus or put it in the bottom bar. In the whole system it is a program of
  its own in ring 3; unloading it ends that program and gives back all its memory.
- A shell opens only through the keeper. Opening its app any other way (Find, a file, an agent) goes to its mode instead.
- Work that must go on (music, a download, an agent, a game) belongs in a program of its own, not in the shell, so it does
  not stop when its shell is let go.

## What was measured

In QEMU without hardware help, two processors, on 0.14.0:

| | |
|---|---|
| Reading a program of 85 to 142 KB from the sealed drive | 30 to 45 ms |
| Memory of a plain app at its start | 1.1 to 1.7 MiB |
| Memory of Music at its start (it holds its sound buffers) | 26 MiB |
| The switcher and three empty shells in the system slot | about 21 KB |

So a plain shell costs one to two MiB while kept ready, and the reading of its file is not what a start waits for.
What a shell holds beyond that (pictures, sound, a model) is what decides whether it can stay loaded.

## Not built yet

- A saved picture of a shell that is not loaded, shown while it starts.
- The list of modes over a film that has the whole screen.
- Letting a kept shell go after half an hour unused, and when memory runs short.
- On the Tablet: a touch screen and its gestures, the keyboard coming up by itself in any field, its letters for other languages, and the
  keyboard at sign-in.
- In NeoMedia: see the end of its part in [MEDIA.md](MEDIA.md).
- In NeoGames: friends, clips of a game, and games made for other systems.
- Helpers that work on a project by themselves, and a plan written by VEGA.
