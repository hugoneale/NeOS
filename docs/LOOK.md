# Changing the interface while it runs

The interface is drawn from a table of numbers (`apps/look.txt`: colours, opacity, corners, light or dark, theme). People, VEGA and the
agents change those numbers, never the code.

Every change goes the same way:

1. **Draft.** Values outside the limits in `apps/look.txt` are refused.
2. **Check.** Text and muted text need a contrast of 4.5 to 1 on their card, and white needs it on the accent. Otherwise nothing changes.
3. **Trial.** The look is on for 20 seconds and then goes back by itself, unless someone keeps it.
4. **Keep.** It is written to `/home/neo/Interface/interface.txt` and used again after a restart. The last eight kept changes can be undone.

A look's text and card colours are made for light or for dark. When someone switches to the other one by hand, the theme's own colours
come back; an accent chosen by hand replaces the look's. Marble gold is light only: a dark look by name brings the lava with it, and
`dark = 1` on marble is refused.

| How | Example |
|---|---|
| An agent, in its chat | the same words, for example `chat quack make it look like windows xp` |
| VEGA | "Make it look like Windows XP", then "keep" or "undo". The looks it knows by name are in `apps/look.txt`; no language model is needed |
| Terminal | `look`, `look corner 6`, `look midnight`, `look keep`, `look undo` |
| File | edit `interface.txt` (lines `token = value`, `-1` for "as the theme has it"), then `look file` |
| Code | `lk_begin`, `lk_put(token, value)`, `lk_go` (0, or 1 + the token in the way), `lk_keep`, `lk_undo`, `lk_trial` (seconds left) |

To make a new number changeable, add a line to `apps/look.txt` and read it with `lk_or(LK_NAME, default)` where it is drawn.
