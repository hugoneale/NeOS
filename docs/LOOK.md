# Changing the interface while it runs

The interface is drawn from a table of numbers (`apps/look.txt`: colours, opacity, corners, light or dark, theme). People, VEGA and the
agents change those numbers, never the code.

Every change goes the same way:

1. **Draft.** Values outside the limits in `apps/look.txt` are refused.
2. **Check.** Text and muted text need a contrast of 4.5 to 1 on their card, and white needs it on the accent. Otherwise nothing changes.
3. **Trial.** The look is on for 20 seconds and then goes back by itself, unless someone keeps it.
4. **Keep.** It is written to `/home/neo/Interface/interface.txt` and used again after a restart. The last eight kept changes can be undone.

A look's text and card colours are made for light or for dark. When someone switches to the other one by hand, the theme's own colours
come back; an accent chosen by hand replaces the look's. Marble gold is light only: there a dark look by name brings the lava with it and
`dark = 1` is refused. Soda Fluid, the theme NeOS starts with, has a dark room of its own (Living colour, below).

## Living colour

Three things make the colours of NeOS one thing that can be changed in a moment (`apps/alive.p`, `tests/test_alive.py`).

**Any accent, everywhere.** The accent is one colour, and the whole system takes its hue: the room and the soda in the glass, the
frost of the bars, the greys of every card, line and field, and the writing. Settings, Look has six ready ones and a strip
round the whole circle of hues; a press on the strip is the token `accent`, the same one a look, VEGA or `look accent 0x1f66c8` sets.
Each colour of the Soda palette is turned in OKLCH by as much as the accent stands from the theme's own (`lc_tint`), so it keeps its
lightness; writing is then moved until it has 4.5 to 1 on its card again (`lc_ink`), and an accent from the strip is made dark enough
for white writing. The wallpaper is turned as it stands in the frame, by one matrix around grey (`lc_grade`). Under the theme's own
accent nothing is turned and every colour is exactly what it was; in the dark the same matrix takes most of the colour out of the wallpaper. Purpose colours (green for done, amber for a warning) and the
colours of app tiles do not turn: they mean something.

**Light and dark.** Soda Fluid has both now: in dark mode the same room stands in the dark and the soda glows in the glass, on the
desktop, at sign-in and in setup. It is not the pale picture darkened: the glass is path traced a second time in a dark
room with a lamp behind the strip (`tools/soda3d`), and `lv_night` (`shell/lava.p`) picks the set. Clear glass is smoky, its edges
gleam and the soda shows where the lamp's light comes through it. Bars, windows, menus and panels are one dark glass; the bars let a
little more through. Nearly grey surfaces take the accent's own hue in the dark, so a blue desktop has blue glass and not green. Marble
gold is still light only.

**The colours follow the sound.** The kernel's mixer notes the loudest sample it mixes (`mix_level`, `kernel/mixer.p`), the shell
turns that into a level of 0 to 256 once a tick (`SYS_SNDLVL`: the square root, so quiet sounds show too; 0 when muted or at volume 0),
and `lc_tick` follows the level: up in about an eighth of a second, down in about four tenths, with a slow swell under both. While
something sounds the wallpaper is fuller in colour (up to nine tenths more, in the dark a little brighter too) and the accent is
fuller and a touch lighter, as far as white writing on it still reads. Writing and cards never move. There is no flash: the test
holds every picture to at most 45 percent of the way from the last one. NeOS has no microphone input yet, so it is the sound NeOS
plays that the colours follow, and since the mix runs about 140 ms ahead of the loudspeaker, the light comes a moment before the sound.

| Setting | Token | What it does |
|---|---|---|
| Colours follow sound: Off, Gentle, Lively, Full | `pulse` 0, 33, 66, 100 (60 when nothing is kept) | how much of the level reaches the colours |
| Reduce motion (Accessibility) | | the colours stay still |

A change of accent, of light or of theme fades across the whole screen (the cross-fade of a change of stage), so nothing jumps.

With a 3D card the processor lights the strip and colours it on its way to the card (`lv_draw_gpu`), so it follows the accent, the
light and the sound there too. A painted background (Lava clean, a grown look) stays as it is on a card. `tools/film_alive.py` makes the films of all this from the simulator and the glass music.

An app that runs as a program of its own (docs/PROGRAMS.md) does not carry these sums: it asks the desktop for each turned colour once (`d_lc_col`) and keeps the answer until the accent, the light or the theme changes. What it works out itself stands at rest; the theme's colours in its drawing list follow the sound, as they are the desktop's.

## A look from a few numbers

A look does not have to be a list of colours. Eight numbers are enough, and everything else is worked out from them (`apps/gene.p`):

| Number | Range | What it decides |
|---|---|---|
| `hue` | 0 to 359 | the colour of the look, as an angle: 27 red, 55 orange, 100 yellow, 145 green, 188 teal, 258 blue, 295 violet, 352 pink |
| `vivid` | 0 to 100 | how strong the colour is, from grey to as strong as the screen can show |
| `harmony` | 0 to 359 | the angle from the first colour to the second one in the background |
| `tone` | 0 to 100 | under 50 the look is dark, from 50 it is light; the further from 50, the darker or lighter |
| `contrast` | 0 to 100 | how far text stands from its card: 4.5 to 1 at the least, 13.5 to 1 at the most |
| `tint` | 0 to 100 | how much of the hue is in the greys |
| `energy` | 0 to 100 | pace: motion runs at 70 to 130 percent, and the background has longer or shorter waves |
| `seed` | 0 to 9999 | which form the background takes |

`corner` and `card_opacity` are part of a look as before.

The colours are worked out in OKLCH, a colour space in which equal steps look equal. So a look keeps its lightness when its hue turns,
a strong colour is brought to the strongest the screen has at that lightness and hue, never to a wrong hue, and text is moved lighter or
darker until it reads on its card. The accent and the bars carry white writing, so they are made as dark as that needs. A grown look
cannot fail the check in step 2. All of it is whole-number arithmetic in P-Type; `tests/test_look_words.py` compares the colours with
exact floating-point maths.

With `scene = 1` the background is drawn from the look too (`th_paint_grown` in `shell/theme.p`): a few long waves cross at angles the
seed chooses, the colour climbs from `scene_a` through `scene_b` to `scene_c` where they add up, and fine lines in the `glow` colour
follow levels of equal height, as on a map. The plasma globe and any later scene can read the same four colours, `energy` and `seed`.

When light or dark is switched by hand while a grown look is on, the same look is grown again for the other light.

## Asking in words

![Six looks, each from one sentence typed to VEGA](img/looks-from-words.jpg)

Any agent, VEGA and the terminal understand plain words, with or without a language model: the words and what each does to the numbers
are in `apps/lookwords.txt`, about 200 of them (colours, light and dark, moods, places, shapes, pace). NeOS has no microphone input
yet, so the words are typed.

| Said | What happens |
|---|---|
| "make it calmer and blue" | hue 258, energy and strength down, softer corners |
| "darker", "a bit rounder", "much more glass" | the number moves from where it is; "a bit" is half a step, "much" nearly two |
| "bluer", "bluish", "more blue" | the hue goes two fifths (or one fifth) of the way to blue, the short way round |
| "make it look like a forest at night" | words add up: green, then dark |
| "neon cyberpunk", "warm paper, square and flat", "pastel pink and bubbly" | whole looks from a few words |
| "surprise me" | every number from the clock; "something different" keeps the colours and changes the background |
| "lava", "marble", "soda" | the theme's own background again |
| "keep", "undo", "go back" | as for every change |

A look that was not grown (the default, or one by name) is first read back into numbers from its accent and card, so "calmer" has
somewhere to start. A sentence is taken as a wish for a look when it has a word such as "make", "theme" or "look" and at least one
word of the list, or when it has nothing but words of the list ("darker please"). A question without such a word is left alone.

## One part at a time: "Change this"

Every menu of the right button ends with **Change this** (`shell/change.p`). It opens a panel that names the part that was pointed at, puts
a line round it and takes a wish in words. The change is on the real desktop at once, for 20 seconds, and goes back by itself; **Keep it**
or **Undo** ends the trial. While it runs the desktop can be used, to see how the change feels, and typing starts the 20 seconds again. The
panel can be switched from "Only this" to "Everything". It uses the words of `apps/lookwords.txt`: no language model, and nothing is sent.

| Pointed at | What changes | Its own numbers |
|---|---|---|
| The desktop | the picture behind the windows | `scene`, `scene_a` to `scene_c`, `glow`, `seed`, `energy` |
| The top bar | its colour | `bar_top` |
| The dock | its colour, the size of its icons, whether the search line shows | `bar_dock`, `dock_size`, `dock_search` |
| A window, a menu, Start | cards, text, buttons, corners, glass, bigger text. All windows share one look | the card's numbers, `accent`, `text_big` |

`bw_go` (`apps/bywords.p`) reads the part's numbers back from what is on the screen, so "darker" and "bluer" start there, moves them by the
words, grows the colours, and puts every number that is not the part's own back. The writing on a bar is pale or dark, whichever has 4.5 to 1
on it. `own` says which parts were changed by themselves, and `room` holds the colour the background and the bars go on following when windows
get an accent of their own. Light and dark are one switch for the whole desktop, so a window made dark takes the rest along, and the panel
says so. A wish for the whole look takes the place of all of it. Words can name the part too: `look make the dock green` in a terminal
changes only the dock. A dock of another height leaves another room to the windows (`taskband`). Test: `tests/test_change.py`.

To teach it a word, add a line to `apps/lookwords.txt`: `word | token=value token+value token-value`.

| How | Example |
|---|---|
| An agent, in its chat | the same words, for example `chat quack make it look like windows xp` |
| VEGA | "Make it calmer and blue" or "Make it look like Windows XP", then "keep" or "undo". The looks it knows by name are in `apps/look.txt`, the words in `apps/lookwords.txt`; no language model is needed |
| Terminal | `look`, `look corner 6`, `look hue 200`, `look midnight`, `look warmer and rounder`, `look keep`, `look undo` |
| File | edit `interface.txt` (lines `token = value`, `-1` for "as the theme has it"), then `look file` |
| Code | `lk_begin`, `lk_put(token, value)`, `lk_go` (0, or 1 + the token in the way), `lk_keep`, `lk_undo`, `lk_trial` (seconds left) |

## Themes: the Theme Maker

**Theme Maker** (`pkg/thememaker`) changes all of NeOS from six main colours. What is changed is on the real desktop at once. The trial of 20
seconds begins again as long as the person is at the app's window (`tm_hold`); **Keep this look** keeps it, and after leaving without that it
goes back by itself. **Ctrl+Alt+Home** brings the look NeOS comes with from anywhere on the desktop, whatever a theme did; Undo takes that back.

| Main colour | Its own numbers | What is worked out from it (`tm_main`, `apps/themes.p`) |
|---|---|---|
| Main | `accent` | everything without a colour of its own turns along (`lc_tint`); made deeper until white words read on it |
| Buttons | `button` | the filled button; the same |
| Bars | `bar_top`, `bar_dock` | the words on a bar are white or dark, whichever reads |
| Windows | `card` | fields, edges, chosen rows and lines (`th_from`, `apps/sdk.p`), light or dark, and the words when they no longer read |
| Words | `ink`, `muted`, `line` | moved lighter or darker until they have 4.5 to 1 on the window |
| Background | `scene`, `scene_a` to `scene_c`, `glow` | a drawn background in shades of it |

**A theme is a file**, `/home/neo/Themes/<name>.theme`, so NeOS Backup copies it with the home folder and it can be sent like any other:

```
NeOS theme 1
name = Meadow
accent = 0x245edb
front = 100
```

The tokens are those of `apps/look.txt`; one that is not named is as NeOS has it. It holds numbers only and nothing in it is run. A file with
another first line, an unknown token, a value outside its limits or words that could not be read is refused whole. What belongs to the
person is neither written nor taken: larger words (`text_big`) and where panels stand. Opening a `.theme` file in Files tries it at once.
Themes in Downloads and on the Desktop are listed beside the ones in Themes, and Export puts a copy on the Desktop.

## The window in use and its buttons

`front` (0 to 100, 35 when nothing is kept) says how much of the accent the title bar of the window in use takes; the ones behind it are greyer
(`wl_mix`, `apps/winbtn.p`). Words and signs on it are the look's ink, white or nearly black, whichever reads. With more contrast
switched on there is no colour.

`winbtn` is the look of Minimise, Maximise and Close: 0 NeOS, 1 Thin, 2 Rounds, 3 Dots, 4 Beads, 5 Gloss, 6 Glass, 7 Flat, 8 Bevel, 9 Words,
10 Arrows. Small ones stand closer together (`wb_room`), and each keeps at least 26 points to press. Which side they stand on and which are
shown is Edit layout's (docs/LATTICE.md). Test for both parts: `tests/test_themes.py`.

To make a new number changeable, add a line to `apps/look.txt` and read it with `lk_or(LK_NAME, default)` where it is drawn.
