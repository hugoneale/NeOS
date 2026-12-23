# NeOS design bible

The rules every NeOS screen follows. If a screen and this page disagree, one of them is a bug: fix the screen, or change the rule
here in the same pull request and say why. All sizes are pixels on a 1920 x 1080 screen.

## 1. What NeOS should feel like

Warm liquid around a calm, solid workspace. The wallpaper and the edges of the glass carry the personality (lava, plasma, marble,
the agents). The places where you read, type and decide stay flat, quiet and predictable.

1. **Content is solid, chrome is glass.** Glass belongs to bars, sheets and window frames. Text never sits on glass that shows
   moving colour.
2. **One of everything.** One icon family, one type ramp, one spacing scale, one accent per theme, one way to close a window.
3. **Show the truth.** A number is measured or it is not shown. A control works, or it is dimmed and says why.
4. **Quiet by default.** The accent marks the one thing to do next and what is selected. Nothing else shouts.
5. **The same place every time.** Controls do not move, hide or change shape depending on context.
6. **Everything by keyboard, everything readable.** Accessibility is part of "done", not a mode.

## 2. Wireframes

### Desktop

```
+-----------------------+                               +-------------------------+
| mark  App  File Edit… |                               | Hive state   o o o o o  |   top bars: 54 high
+-----------------------+                               +-------------------------+
        +------------------------------+
        | Title                - [] x  |   window
        |  +------------------------+  |
        |  | content (solid)        |  |
        |  +------------------------+  |
        +------------------------------+
+---------------+         +----------------------+        +-----------------------+
| pinned apps   |         | search               |        | net  controls  load  t|   bottom bars: 62 high
+---------------+         +----------------------+        +-----------------------+
```

The four bars are flush with the screen edges. Sheets (app drawer, Hive, System controls, System resources) grow from the bar that
opened them and touch it. One sheet is open at a time; Esc or a click outside closes it.

### Window

```
+--------------------------------------------------+  radius 16
| 16  Title                          [-][□][×]  8  |  title bar 36
| 8 +------------------------------------------+ 8 |
|   | 24                                       |   |  content card, radius 8
|   |    toolbar: 36 high, 8 between buttons   |   |
|   |    16                                    |   |
|   |    content                               |   |
|   |    status line: caption, muted           |   |
| 8 +------------------------------------------+ 8 |
+--------------------------------------------------+
```

### Sidebar page (Settings, Files)

```
| sidebar 220        | 32 | Page title (title)                        |
| [icon] Item   40   |    | Section (small, accent text)              |
| [icon] Selected    |    | Label (body)                    [control] |  row 64
| [icon] Item        |    | What it does (small, muted)               |
```

Label left, control right-aligned on one edge. A group of choices sits under its label, not beside it.

### Dialog and empty state

```
| Heading: the question            |     |            [icon 32]            |
| What happens, in one sentence    |     |   Nothing here yet (heading)    |
|            [Cancel] [Delete]     |     |   What to do about it (small)   |
                                         |        [the action]             |
```

The confirming button is last (rightmost), is named with its verb, and is filled with the danger colour when it destroys something.

## 3. Spacing

A 4 px base. Only these steps: **4, 8, 12, 16, 24, 32, 48**.

| use | step |
|---|---|
| icon to its label | 8 to 12 |
| between controls in a group | 8 |
| inside a row or button, left and right | 16 |
| between groups | 24 |
| content card padding | 24 |
| between page sections | 32 |

## 4. Shape and depth

| token | radius | used by |
|---|---|---|
| XS | 4 | meters, markers, small swatches |
| S | 8 | buttons, fields, rows, the content card, tooltips |
| M | 12 | tiles, grouped cards; app tiles use a quarter of their size |
| L | 16 | windows, menus, dialogs |
| XL | 24 | edge sheets and bars |
| full | height / 2 | switches, slider tracks and thumbs only |

Nested corners are concentric or smaller: an inner radius is never larger than the one around it. A snapped or maximised window and
any edge that meets the screen is square. Depth has three levels only: flat (content), bar (small shadow), floating (window, sheet,
menu: larger shadow, and larger again for the focused window).

## 5. Type

Outfit for the interface, JetBrains Mono for the terminal and code. Nothing below 14.

| style | size | weight | used for |
|---|---|---|---|
| caption | 14 | medium | column heads, badges, status lines |
| small | 16 | regular | descriptions, menus, secondary text |
| body | 18 | regular | labels, lists, document text |
| control | 18 | medium | buttons, window titles, tabs |
| heading | 22 | medium | card and dialog headings |
| title | 31 | medium | page titles |
| display | 58 | medium | setup and sign-in only |
| clock | 150 | light | sign-in only |
| mono | 15, 18 | regular | terminal, code |

Two weights in any one window (regular and medium). Sentence case everywhere: "Privacy and security", not "Privacy And Security".
Left-aligned, except labels under icons, dialog buttons and the sign-in screen. Numbers in columns are right-aligned. Text that does
not fit ends with an ellipsis, never cut mid-glyph or drawn outside its box.

## 6. Colour

Code asks for a role, never for a hex value. Roles live in `apps/sdk.p` (`th_*`) and change with the theme.

| role | dark | light | use |
|---|---|---|---|
| surface | #1B1218 | #FFFFFF | content card |
| ink | #F6EAEC | #300F12 | text and icons (15.6:1 / 17.5:1) |
| muted | #B9A2A8 | #664850 | secondary text (7.7:1 / 8.1:1) |
| line | #4A3A40 | #EBD5DA | separators (decoration only) |
| outline | #8A727A | #9A7F86 | the edge of an input (4.2:1 / 3.7:1) |
| accent | theme | theme | fills: primary button, switch on, selection marker |
| accent text | accent 45 % lighter | accent 15 % darker | accent-coloured words (`th_acc_text`) |
| on accent | #FFFFFF | #FFFFFF | text on an accent fill |
| danger | #C8102E | #C8102E | destructive fills, close on hover |
| good / warning | #6FD08C / #F2C744 | #1F7A40 / #8A5A00 | states, always with a word or a shape |

| theme or chosen accent | accent fill |
|---|---|
| Lava plasma, red | #C8102E |
| Lava clean | #B4471F |
| Liquid marble gold | #8A6212 |
| orange, blue, green, violet, grey | #A85A00, #1F66C8, #1F7A40, #7B3FC4, #5B6472 |

Every accent fill holds white text at 4.5:1 or better.

One primary (filled) button per view. Selection is a tint of the accent plus a 3 px accent marker, so it does not rely on colour
alone. Never use colour as the only sign of anything.

## 7. Icons

One family, drawn from strokes in `shell/icons.p`, so it is sharp at any size.

- Grid 24 x 24, live area 20 x 20 (2 px padding). Stroke 1.8 units, round ends and joins. Outlines only.
- One metaphor per icon, front on, no text or letters, no perspective, no gradient.
- Sizes: 16 in dense lists, 20 in rows and sidebars, 24 in bars and toolbars, 32 in empty states.
- An icon takes the colour of the text beside it. It is accent-coloured only to show a selection or a live state.
- **App tile:** a rounded square, neutral fill, the app's glyph at 60 % of its size. The same tile is used in the pinned
  bar, the app drawer, search results, Settings and Task Manager. Apps are told apart by shape and name, not by colour.
- The agent characters and the NeOS mark are illustrations, not icons. They keep their own colours.
- An icon-only control has a tooltip with its name.

## 8. Controls

| control | rule |
|---|---|
| button | 36 high, radius S, 16 side padding. Primary (accent fill), secondary (neutral fill), quiet (text only) |
| field | 36 high, radius S, surface slightly lifted from the card, 1 px outline, 2 px accent outline when focused |
| switch | 46 x 26, for a setting that takes effect at once |
| segmented control | 2 to 5 exclusive choices; the chosen one is filled with the accent |
| list row | 40 high in sidebars and menus, 36 in dense tables, radius S |
| window buttons | 28 x 28, radius S, 46 centre to centre: minimise, maximise, close, top right. Neutral; close turns danger on hover |
| slider | 6 px track, 18 px thumb, the value beside it |

Every control has five states: rest, hover (8 % ink wash), pressed (14 %), focused (2 px accent ring, 3:1 against its
surroundings) and disabled (40 % opacity, with the reason on hover). A press acts on release, so sliding off cancels.
Smallest hit area: **32 x 32**, even where the drawing is smaller.

## 9. Material

| layer | opacity of the tint | note |
|---|---|---|
| content card | 94 % or more | where reading happens |
| window frame, menu, dialog | 88 to 96 % | focused window is the more solid |
| bars and sheets | 77 to 92 % | blurred backdrop |

Marble gold is solid stone with a gold edge instead of glass. Any new theme must pass `tests/test_contrast.py` before it ships.

## 10. Motion

[MOTION.md](MOTION.md) holds the numbers. Motion explains where something came from or went; nothing moves on its own except
the wallpaper and the agents, and Settings can stop both. Under 250 ms for controls, about 340 ms for a full screen. "Reduce motion"
removes travel and keeps state changes.

## 11. Words

- Say what happens: "Delete 3 files", not "OK". Buttons are verbs; "…" only when more input is needed before anything happens.
- One name per thing: Files, Recycle bin, Hive, System controls, System resources.
- Errors say what happened and what to do, in one sentence each. No codes alone, no blame.
- Empty places say what goes there and offer the next action.
- British spelling (colour, personalisation). No full stop after a one-line label.

## 12. Accessibility

- Text 4.5:1 or better, checked from real frames (`tests/test_contrast.py`). The parts of icons and controls you need to see, 3:1.
- Targets at least 32 x 32 (WCAG 2.2 asks 24 x 24), checked by `tests/test_controls.py`.
- Every action is reachable by keyboard with a visible focus ring (`tests/test_keyboard.py`).
- "High contrast" turns muted text into ink. "Reduce motion" stops travel. Screen sizes from 1280 x 720 (`tests/test_layout.py`).

## 13. Before you merge a screen

- [ ] Only spacing steps, radius tokens, type styles and colour roles from this page
- [ ] One primary button at most; destructive actions say their verb and can be undone or ask first
- [ ] Icons from `icons.p`; app tiles identical to the pinned bar
- [ ] Hover, pressed, focus and disabled drawn; keyboard reaches everything
- [ ] Empty, long-text, many-items and 1280 x 720 cases looked at
- [ ] Looked at in all three themes and in light mode; contrast, controls, keyboard and layout tests pass

## 14. Where these rules come from

- [Apple HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials): glass is a layer for controls and
  navigation, not for content; use the more opaque variant where there is a lot of text.
- [Nielsen Norman Group on Liquid Glass](https://www.nngroup.com/articles/liquid-glass/): text over busy imagery, crowded targets,
  controls that move and motion for its own sake are what go wrong with glass interfaces.
- [Windows typography](https://learn.microsoft.com/en-us/windows/apps/design/signature-experiences/typography),
  [geometry](https://learn.microsoft.com/en-us/windows/apps/design/signature-experiences/geometry) and
  [app icons](https://learn.microsoft.com/en-us/windows/apps/design/iconography/app-icon-design): a short type ramp in sentence
  case, small consistent radii, one metaphor per icon, flat and front on.
- [Fluent 2 layout](https://fluent2.microsoft.design/layout): a 4 px spacing ramp.
- [GNOME writing style](https://developer.gnome.org/hig/guidelines/writing-style.html): verbs on buttons, ellipsis only when more
  input is needed.
- [WCAG 2.2](https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/) and
  [non-text contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast): target size, focus and contrast floors.
