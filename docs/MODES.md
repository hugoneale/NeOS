# Modes

NeOS has four modes. Each but the desktop is one shell that covers the whole screen.

| Mode | Shell | What it is for |
|---|---|---|
| Desktop | the desktop itself | windows, the bars, everything else |
| Games | `pkg/modegames` | a library and a running game, for a controller |
| Films and music | `pkg/modemedia` | watching and listening from the sofa |
| AI and projects | `pkg/modeai` | the agents and the work they do |

The three shells are empty for now: each shows its name and a count, which is enough to see what being kept ready keeps.
The keeper of the modes is `shell/mode.p`. Its test is `tests/test_modes.py`, in the simulator.

## The switcher

The switcher is the logo in the top left corner, at the same place in every mode. It shows the mode in front.
Pressed, it hangs the four logos under it, with no words:

- a ring marks the mode in front,
- a green dot marks a mode that is kept ready, so going there is at once,
- a logo with neither starts its shell first.

A logo says its name, and which of the three it is, once the pointer has rested on it for two seconds.

From the keys: Super+Space opens the list, and in a mode the Super key alone does. Then the arrows or Tab and Enter choose,
1 to 4 go straight to a mode, Esc closes. Super+1 to 4 and Super+Tab were taken already (the screens and Task View).

On the desktop the corner used to hold the NeOS mark, which opened the system menu. That menu now opens from the name of the
app beside it, and from the right button on the corner as before.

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
- Holding a running game still while another mode is in front.
- The list from a controller (holding the NeOS button), and over a game or film that has the whole screen.
- Letting a kept shell go after half an hour unused, and when memory runs short.
- The shells themselves.
