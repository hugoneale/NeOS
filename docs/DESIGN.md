# NeOS design bible

The rules every NeOS screen follows. If a screen and this page disagree, one of them is a bug: fix the screen, or change the rule
here in the same pull request and say why. Sizes are pixels on a 1920 x 1080 screen.

The target is Hugo's three Milestone 2 mock-ups (app drawer, Hive panel, System resources panel), kept in the project files under
`neos-design/`. Parts of this page describe that target and are not built yet; section 15 says which.

## 1. What NeOS should feel like

Frosted, warm-white glass floating over a slow lava lamp. The lava carries the personality. Everything in front of it is light,
quiet and easy to read, with soft pastels that say what a thing is for.

1. **The lava is behind, the work is in front.** Text always sits on a surface solid enough to read, whatever the lava is doing.
2. **Pastel means purpose.** A colour tells you what kind of thing you are looking at, the same way everywhere (section 6).
3. **One home for each control.** A control has one place on screen. Menus and keyboard shortcuts may repeat it; other buttons may not.
4. **Panel or window, same thing.** A tool is built once and can live docked at a side or as a window (section 3).
5. **Show the truth.** A number is measured or it is not shown. A control works, or it is dimmed and says why.
6. **Fluid, and never in the way.** Motion follows the hand and can always be interrupted.
7. **Everything by keyboard, everything readable.** Accessibility is part of "done".

## 2. The desktop

```
 10 px from every edge
+--------------------------------------------------------------------------------------+
| mark  App  File Edit View Window Help            (Hive ready) VEGA  me  bat wifi bell pwr |  top bar, 48
+--------------------------------------------------------------------------------------+
      +-----------------------------+                          +---------------------+
      | [icon] Title       -  []  x |                          | Panel title     ... |
      | sidebar | toolbar           |                          | (status pill)       |
      |         | content           |                          | cards               |
      |         |                   |                          |                     |
      +-----------------------------+                          | [Action] [Action]   |
                                                               +---------------------+
        +----------------------------------------------------------------------+
        | [f][w][t][s][e][v] | :::      ( Search apps, files and the web )   load  9:52 |  dock, 58
        +----------------------------------------------------------------------+
```

- The top bar and the dock are single floating bars with rounded ends: dark tinted glass with white text and icons.
- Windows, panels and the app drawer are light frosted glass with dark text.
- The app drawer opens above the search field: favourites, all apps, recent files, and filters for apps, files, settings and web.

### One home for each control

The mock-ups draw a few controls twice. This is where each one lives.

| control | its home | removed from |
|---|---|---|
| Wi-Fi and network state | top bar | signal bars in the dock |
| Lock, restart, power off | power button in the top bar | quick actions in the app drawer |
| Settings | pinned app in the dock | second gear beside the clock |
| Quick controls (brightness, sound, theme) | battery and Wi-Fi cluster in the top bar | gear beside the clock |
| An app marked as favourite | Favourites in the drawer | All apps, while it is a favourite |
| Load, memory, tasks | System resources panel, opened by the load graph in the dock | the separate System monitor app |
| The full process list | Task Manager, opened from that panel | |
| Agents | Hive panel, opened by the Hive pill | |
| Talking to VEGA | chat panel, opened by the VEGA icon | |

## 3. Panels

A panel is a tool docked to a side of the screen. The same view can be a window; only the frame changes.

```
+-------------------------------------+   width 468 (360 to 640), radius 16
| Title                 [pin][out][x] |   heading; pin = always on top, out = make it a window
| (status pill)                       |
|-------------------------------------|
| content: cards or groups, 20 inset  |   scrolls; header and footer stay
|-------------------------------------|
| [ Primary action ] [ Second action ]|   at most two, equal width
+-------------------------------------+
```

- **Open:** it slides in from the side it lives on, from its button or by dragging inwards from the screen edge.
- **Panel to window:** the pop-out button, or drag the header away from the edge. **Window to panel:** the dock button, or drag the
  title bar to a side and hold until the panel outline appears. A quick drop at the edge still snaps the window to half the screen.
- **Always on top:** the pin keeps a panel or a window above the rest and shows as pressed. Pinned items stack in the order they
  were pinned and never cover the bars.
- **State survives:** scroll position, text being typed, tabs and selection stay the same through the change.
- One panel per side by default; a second one on the same side becomes a tab in it. Side, width and pin are remembered per panel.
- Windows are not resized when a panel opens. A maximised window makes room for a pinned panel.
- Esc closes a panel that is not pinned, and focus returns to what opened it.

| panel | purpose colour | what it answers |
|---|---|---|
| Hive | violet | What are my agents doing, and does one need me? |
| Agent management | violet | Which agents exist, what may each do, what did it change? |
| Chat (one per conversation) | violet | Talk to VEGA or an agent beside your work |
| System resources | green | Is the computer healthy, and what is using it? |
| JEPA and kernel | green | What is the predictor doing, what does the kernel schedule? |
| Devices | blue | Which computers run NeOS with this one, and what do they share? |
| Settings | slate | Change how the computer works |
| Personalisation and design kit | rose | Change how it looks, with a live preview |

## 4. Spacing, shape and depth

A 4 px base. Only these steps: **4, 8, 12, 16, 20, 24, 32, 48**. Icon to label 8; between buttons 8; inside a button 12 to 16;
inside a card or panel 20; between groups 24.

| token | radius | used by |
|---|---|---|
| XS | 4 | meters, small swatches |
| S | 8 | buttons, fields, rows, tabs, tooltips |
| M | 12 | cards, app tiles, previews |
| L | 16 | windows, panels, drawer, bars, menus |
| full | height / 2 | pills, chips, switches, slider thumbs, the search field in the dock |

An inner radius is never larger than the one around it. An edge that meets the screen edge is square, such as a snapped window.
Three levels of depth: resting (content, no shadow), raised (cards, 1 px light edge), floating (windows, panels, drawer: soft wide
shadow, deeper for the focused window).

## 5. Type

Inter for the interface: a neutral face made for screens, matching the mock-ups. Outfit stays in the NeOS wordmark, the sign-in
clock and the start-up. JetBrains Mono for the terminal and code.

| style | size | weight | used for |
|---|---|---|---|
| caption | 13 | medium | column heads, badges, chips |
| small | 15 | regular | descriptions, menus, status |
| body | 16 | regular | labels, lists, document text |
| control | 16 | medium | buttons, tabs, window titles |
| heading | 20 | medium | card and section headings |
| title | 28 | medium | page and panel titles |
| mono | 15, 18 | regular | terminal, code |

Nothing below 13. Sentence case everywhere. Left-aligned, except labels under tiles, dialog buttons and sign-in. Columns of numbers
are right-aligned. Text that does not fit ends with an ellipsis, never cut through a letter or drawn outside its box.

## 6. Colour

Code asks for a role, never for a hex value.

### Purpose colours

Six pastels. **Tint** is the fill of a card, tile or chip, **bar** is for progress and graphs, **ink** is for glyphs and words on the
tint. Ink on tint is 5.4:1 or better in light and 7.2:1 or better in dark.

| purpose | means | tint | bar | ink | dark tint | dark ink |
|---|---|---|---|---|---|---|
| violet | agents, AI, chat | #E8E2F8 | #8E87EC | #5B3FB0 | #352C52 | #C9BBFF |
| blue | network, web, other devices | #D9EAF8 | #5B9BDD | #1D5C9E | #1F3850 | #A9D2FA |
| green | code, running, healthy | #DAF1E3 | #4FB286 | #1B6B47 | #1D3F30 | #9EE0BD |
| amber | files, storage, documents | #FAE6CC | #E79E5B | #8A4B08 | #4A3218 | #FFCB94 |
| rose | media, looks; also power, delete, failure | #F9DAD9 | #D9707A | #A3283A | #4D2229 | #FFB3B8 |
| slate | the system itself | #D9DFE6 | #7A8796 | #43505F | #323A44 | #C3CEDA |

- One purpose colour per card. A screen may hold several cards of different purposes, but a colour never decorates.
- Colour is never the only sign: a word, a number or an icon says the same thing.
- Agents keep their colour everywhere they appear: Hive card, task list, chat, change history.

### Base roles

| role | light | dark | use |
|---|---|---|---|
| surface | #F7F1F1 | #1B1218 | content |
| ink | #300F12 | #F6EAEC | text and icons |
| muted | #664850 | #B9A2A8 | secondary text |
| outline | #9A7F86 | #8A727A | the edge of an input, 3:1 or better |
| line | #EBD5DA | #4A3A40 | separators, decoration only |
| accent | from the theme | from the theme | the one primary button, switches, selection |
| on bar | #FFFFFF | #FFFFFF | text and icons on the top bar and dock |

Every accent holds white text at 4.5:1 or better: red #C8102E, lava clean #B4471F, marble gold #8A6212, orange #A85A00,
blue #1F66C8, green #1F7A40, violet #7B3FC4, grey #5B6472.

## 7. Icons

One family, drawn from strokes in `shell/icons.p`, so it is sharp at any size.

- Grid 24 x 24 with 2 px padding. Stroke 1.8 units, round ends. One metaphor, front on, no letters.
- Sizes: 16 in dense lists, 20 in rows and toolbars, 24 in bars, 32 in empty states.
- **App tile:** a rounded square in the app's purpose tint with its glyph in the purpose ink, radius a quarter of its size. The same
  tile in the dock, the drawer, search, Settings, Task Manager and the title bar.
- In a toolbar, an icon sits before its word and takes the colour of the word. An icon-only button has a tooltip.
- The agent characters and the NeOS mark are illustrations. They keep their own colours.

| purpose | apps |
|---|---|
| violet | VEGA |
| blue | Browser |
| green | Terminal, Calculator, Task Manager |
| amber | Files, Editor |
| rose | Images, Getting Started |
| slate | Settings |

## 8. Components

| component | rule |
|---|---|
| button | 36 high, radius S, icon then label. One primary per view, the rest neutral with a thin edge |
| field | 36 high, radius S, 1 px outline, 2 px accent outline when focused |
| tabs, filters | one track with the chosen tab raised; 2 to 6 choices |
| status pill | full radius, small text, a dot and a word: "● Healthy, 8 cores" |
| chip | full radius, caption, purpose tint: "Local", "Cloud" |
| card | radius M, purpose tint or surface, 20 inside: icon or face, name, one line of state, progress |
| progress | 6 px, purpose bar colour, with the number beside it. No number known: no percentage shown |
| graph | thin line in the bar colour with a soft fill, last 60 samples, the current value in words beside it |
| list row | 36 to 40 high, radius S; selected = accent tint and a 3 px marker |
| switch | 46 x 26, takes effect at once |
| window buttons | minimise and maximise are plain glyphs that lift under the pointer; close is a red disc. Areas 44 x 32 |

Every control has five states: rest, hover (a light wash), pressed (moves in), focused (2 px accent ring) and disabled (dimmed, with
the reason on hover). It acts on release, so sliding off cancels. Smallest hit area **32 x 32**.

A destructive button names what it destroys and asks first or can be undone. "Force quit all" asks first and leaves the system's own
processes alone.

## 9. Glass

| layer | tint opacity | note |
|---|---|---|
| content and sidebars | 92 % or more | where reading happens |
| panels, drawer, window frame | 80 to 92 % | blurred backdrop |
| bars | 60 to 75 %, dark tint | white text, 4.5:1 over the brightest lava |

Backdrops are blurred once and reused while nothing behind them moves much. A theme ships only when `tests/test_contrast.py` passes.

## 10. Motion and speed

[MOTION.md](MOTION.md) holds the numbers.

- Something visible answers a press within 100 ms (`tests/test_latency.py`). Transitions take 150 to 340 ms.
- Panels, windows and the drawer move on springs, keep their speed when you change your mind, and follow the hand exactly while dragged.
- The lava is slow, takes only the time left over, and drops its own frame rate before anything in front of it stutters.
- "Reduce motion" removes travel and stops the lava. Nothing blinks or loops to get attention.

## 11. Words

- Buttons are verbs that say what happens: "Delete 3 files", not "OK". "…" only when more input is needed first.
- One name per thing: Files, Recycle bin, Hive, System resources, Task Manager, VEGA.
- Errors say what happened and what to do next. Empty places say what goes there and offer the action.
- British spelling. No full stop after a one-line label.

## 12. Accessibility

- Text 4.5:1 or better, measured from real frames. The parts of icons and controls you need to see, 3:1.
- Targets at least 32 x 32 (WCAG 2.2 asks for 24 x 24), checked by `tests/test_controls.py`.
- Every action works from the keyboard with a visible focus ring, including docking, popping out and pinning a panel.
- High contrast, reduce motion, and screens down to 1280 x 720.

## 13. Changing the interface from the Hive

Agents may restyle and replace parts of the interface, within these limits.

1. **Looks are data** (`apps/look.txt`, one table for everything). Roles, purpose colours, sizes and panel layouts are named values an agent can propose. It cannot draw outside them.
2. **Propose, preview, keep.** A change arrives as a card in the Hive with a before and after. Previewing applies it for 20 seconds, and
   it goes back by itself unless the person keeps it.
3. **Checked before it is offered.** Contrast, target size, control and frame-time tests must pass, or the proposal is not shown.
4. **Always a way back.** Each change is in the agents' ledger with who, what and why, and undo restores the version before. Holding Shift
   at sign-in starts with the built-in look.
5. **Never through this door:** sign-in, permission prompts, the Hive's own approval card and the recovery screens. An agent cannot
   restyle the thing that asks for consent.

## 14. Before you merge a screen

- [ ] Spacing, radius, type and colour come from this page; purpose colour matches section 6
- [ ] No control that already has a home elsewhere (section 2)
- [ ] Works as a panel and as a window, if it is a tool
- [ ] Every control does something, answers within 100 ms, and has hover, pressed, focus and disabled states
- [ ] Every number is measured
- [ ] Empty, long-text, many-items and 1280 x 720 looked at, in every theme
- [ ] Contrast, controls, keyboard, layout and frame tests pass

## 15. Built, and still to build

| part | state |
|---|---|
| One icon family, shared app tile, spacing and radius steps, themed fields, flat buttons | built |
| Purpose colours, Inter, coloured app tiles | built |
| Floating top bar and dock, light panels, lava lamp wallpaper | to build |
| Panel to window and back, drag from the side, always on top | to build |
| Hive, Resources and Settings as panels; Chat, Devices, JEPA and kernel, Agent management, Personalisation | to build |
| Interface changes proposed by agents (section 13) | to build |

## 16. Where these rules come from

- [Apple HIG: Materials](https://developer.apple.com/design/human-interface-guidelines/materials): glass is a layer for controls and
  navigation; use the more opaque kind where there is a lot of text.
- [Nielsen Norman Group on Liquid Glass](https://www.nngroup.com/articles/liquid-glass/): text over busy pictures, crowded targets,
  controls that move and motion for its own sake are what go wrong with glass.
- Windows [typography](https://learn.microsoft.com/en-us/windows/apps/design/signature-experiences/typography),
  [geometry](https://learn.microsoft.com/en-us/windows/apps/design/signature-experiences/geometry) and
  [app icons](https://learn.microsoft.com/en-us/windows/apps/design/iconography/app-icon-design): a short type ramp in sentence case,
  few radii, one metaphor per icon.
- [Fluent 2 layout](https://fluent2.microsoft.design/layout): a 4 px spacing ramp.
- [GNOME writing style](https://developer.gnome.org/hig/guidelines/writing-style.html): "…" only when more input is needed.
- WCAG 2.2: [what is new](https://www.w3.org/WAI/standards-guidelines/wcag/new-in-22/) and
  [non-text contrast](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast).
