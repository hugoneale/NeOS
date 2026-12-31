# Tooltips

Rest the pointer on anything for two seconds and NeOS says what it does. That holds for the bars, the desktop, every window, every
app, sign-in, setup and the installer. Nothing has to be switched on.

- It comes after two seconds at rest and goes when the pointer leaves, a button or a key is pressed, or the wheel turns. After a press or a key
  it stays away until the pointer has moved, also when something else has come up under it. On a large area (a page, a canvas) it also goes after six seconds.
- The keyboard counts too: a control reached with Tab says what it does after the same two seconds.
- A dimmed control says what it does and then why it cannot be used.
- The bare desktop and the empty ground of a window say nothing.
- NeBoot's own screens (unlock, boot menu) are used with the keyboard and say everything on the screen, so they have none.

## Giving a control its words

`tests/test_tips.py` fails for every control without words, so a new control needs a line. Words are not in the code. They are in:

| Whose | File |
|---|---|
| The shell: bars, dock, All apps, messages, sign-in | `tips/shell.txt` |
| Entries of menus, by their word | `tips/menus.txt` |
| Files, Settings, the small tools, the system apps, the panels, the installer | `tips/files.txt settings.txt tools.txt system.txt panels.txt install.txt` |
| An app in a folder of its own | `pkg/<name>/tips.txt` (needs no `app` line) |
| A row of Settings that says nothing under its name | `tips/setrows.map` |

A line is `numbers|what it does` or `numbers|Name|what it does`. The name is for a control without a word on it.

```
app A_CALC
about|A calculator: everyday sums, science, numbers for programmers, and changing one unit into another.
374|Turns the two units round.
99|Clear|Clears everything and starts again.
350-359|Shows the units of this kind.
```

- `about` is what the whole app is for: its tile in the dock and All apps, and its title bar.
- Numbers are those given to `btn`, `hit` and the others, or constants (`UX_START`, `UX_OPT+1`).
- When a number means one thing on one page and another on the next, the app says which page it draws with `tip_page(n)`, and the
  file has `== n` before the lines of that page. `== all` goes back to what holds everywhere.
- Something to read rather than press, such as a graph: `tip_area(n, x, y, w, h)` in the app and `~n|...` in the file.
- Words only known while running: `tips(id, s)`. A word from the app's own strings: `tip(id, AT_...)`.

How to write one: say what happens, in one or two short sentences, in words anybody knows. Add what cannot be seen: the key that does the
same, whether it can be undone, whether it asks first. Do not repeat the word on the button. At most 240 letters.

## How it works

`tools/gentips.py` packs all of it into `build/tipgen.p` (about 60 KB of words in 25 KB). `shell/tip.p` finds what lies under the pointer
in the table of controls (`shell/ux.p`), reads the packed words through once, and draws them last. A program outside the kernel sends its
pages and areas with its drawing (`prog/sdk.p`, 48 to 50 in `apps/prog.p`); the words stay with the desktop. The time is real time, so
"Reduce motion" does not make tips come sooner; it only leaves out the fade.
