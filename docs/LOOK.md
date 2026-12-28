# Changing the interface while it runs

The interface is drawn from a table of numbers (`apps/look.txt`: colours, opacity, corners, light or dark, theme). People, VEGA and the
agents change those numbers, never the code.

Every change goes the same way:

1. **Draft.** Values outside the limits in `apps/look.txt` are refused.
2. **Check.** Text and muted text need a contrast of 4.5 to 1 on their card, and white needs it on the accent. Otherwise nothing changes.
3. **Trial.** The look is on for 20 seconds and then goes back by itself, unless someone keeps it.
4. **Keep.** It is written to `/home/neo/Interface/interface.txt` and used again after a restart. The last eight kept changes can be undone.

A look's text and card colours are made for light or for dark. When someone switches to the other one by hand, the theme's own colours
come back; an accent chosen by hand replaces the look's. Marble gold and Soda Fluid are light only: a dark look by name brings the lava with it,
`dark = 1` on marble is refused, and on Soda Fluid, the theme NeOS starts with, any dark look brings Lava clean.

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

To teach it a word, add a line to `apps/lookwords.txt`: `word | token=value token+value token-value`.

| How | Example |
|---|---|
| An agent, in its chat | the same words, for example `chat quack make it look like windows xp` |
| VEGA | "Make it calmer and blue" or "Make it look like Windows XP", then "keep" or "undo". The looks it knows by name are in `apps/look.txt`, the words in `apps/lookwords.txt`; no language model is needed |
| Terminal | `look`, `look corner 6`, `look hue 200`, `look midnight`, `look warmer and rounder`, `look keep`, `look undo` |
| File | edit `interface.txt` (lines `token = value`, `-1` for "as the theme has it"), then `look file` |
| Code | `lk_begin`, `lk_put(token, value)`, `lk_go` (0, or 1 + the token in the way), `lk_keep`, `lk_undo`, `lk_trial` (seconds left) |

To make a new number changeable, add a line to `apps/look.txt` and read it with `lk_or(LK_NAME, default)` where it is drawn.
