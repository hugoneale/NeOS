# NeOS design bible

The rules every NeOS screen follows. If a screen and this page disagree, one of them is a bug: fix the screen, or change the rule
here in the same pull request and say why. Sizes are pixels on a 1920 x 1080 screen.

The target is Hugo's Milestone 2 pictures (app drawer, Hive panel, System resources panel, start-up screen), kept in the project
files under `neos-design/`. **When this page and a picture disagree, the picture wins** and this page is corrected. Section 15 says
what is not built yet.

## 0. The Soda Fluid theme

Soda Fluid is the theme NeOS starts with (`TH_SODA` in `shell/theme.p`). Its colours, pale bars, frost and dark writing are built on every
screen from start-up to the desktop, over the live glass and soda (`shell/soda.p`, docs/GPU.md); section 15 says what exists. Where this
section and a later one disagree about colour, bars, glass or the background, this section describes Soda Fluid and the later one Lava clean
and Marble gold, which can still be chosen in Personalise. Lava plasma is gone: its lamp now holds the soda. Setup, sign-in, the installer
and start-up stand in the soda room whatever the theme.
Layout, spacing, type sizes, components, words and accessibility rules below do not change.

**What it should feel like.** A pale, quiet room with one piece of thick clear glass in it, part filled with pink soda that moves slowly.
Everything in front is light pink frost with dark ink. Nothing is dark except the words.

### The background

| part | rule |
|---|---|
| shape | the NeOS infinity knot as a tube of thick clear glass, standing still |
| glass | clear, no tint, index 1.5, wall about a quarter to a third of the tube radius; light bends at every surface (Snell), reflects by Fresnel, and total inner reflection is kept |
| soda | translucent coral, about #F08078 where deep and paler where thin; index 1.33; it fills the tube to a level a little over half the knot's height, with a free surface |
| room | wall #F7E0DE with a lighter pool behind the knot, floor a shade deeper with faint rings, a soft shadow and a pink light patch under the glass |
| light | soft white from the upper left and above; darker cards out of view at both sides, so the glass has edges |
| effort | the glass is traced once and kept; each frame only the soda is added up. Under a solid window nothing is drawn (section 10) |

### Frost and colour

| role | value | use |
|---|---|---|
| room | #F4DEDE | what shows where nothing is drawn |
| bar frost | white-pink, 60 to 74 % opaque, blur 30 | the top bar and the dock: **light, with ink text**, no longer dark |
| window frost | #FFF7F6 at 58 % by the title, #FFFAFA at 80 % and more where people read | windows, panels, the drawer |
| sheet | #FFFDFD at 62 to 92 % | content areas, fields, buttons |
| ink | #300F12 | text and line icons, on every frost |
| muted | #664850 | secondary text |
| edge | #E6D3D6 | the thin edge of fields and buttons |
| rim | #FFFFFF, 1 px outside and 1.5 px along the top inside | every floating surface: this is what makes it read as glass |
| shadow | rgb(140,60,70) at 14 to 36 % | all shadows are warm rose, never black |
| accent | #C43D4E (white on it is 4.9:1) | the one filled button, the close disc, focus |
| logo | #C8102E, bare | the flat crimson mark stands bare on bars and sheets, since both are light now |

- Purpose colours (section 6) keep their tints and inks. On pink frost a card sits on a sheet, never straight on the frost.
- Ink on the brightest frost over the brightest soda must still measure 4.5:1 from real frames. Text never stands on the room or the glass itself.
- A window that is not in front goes a little softer and 10 % more see-through; it does not go darker.
- Dark mode of Soda Fluid: the same glass in a dark room, lit from behind (docs/LOOK.md, Living colour). Its name is Charcoal: near-black with a little warmth. Bars, windows, menus and panels are one dark glass, cards on it are clearly lighter, writing is pale and a thin gleam is the edge. The wallpaper is smoked glass (`LC_SMOKE` and `LC_DIM` in `apps/alive.p`): a sixth of its colour stays, and more comes up while something plays.
  App tiles are a lighter pane of the same dark glass, not white: the picture shines, not the tile. **The accent is kept for what matters**: the button that
  finishes a task, a switch that is on, today, what is being typed or walked to. What is selected is a lighter layer (`th_sel`), sliders and used
  space are pale (`th_far`), focus edges and the close button are grey. Note paper is the glass with a little amber in it.
- Only the window in front has a red close button; the ones behind it have a grey one. In the dark all are grey, the one in front a little lighter.

### Objects with depth

Soft 3D objects (app icons, illustrations in empty states and in setup) are lit like the room: light from the upper left, a warm rose shadow,
pastel bodies, one white highlight. They come from the pastel 3D icon pack, not from this page. A 3D object never carries text, and it sits on
frost or a sheet with a rim, so it reads as resting on glass.

## 1. What NeOS should feel like

Frosted, warm-white glass floating over a slow lava lamp. The lava carries the personality. Everything in front of it is light,
quiet and easy to read, with soft pastels that say what a thing is for.

1. **The lava is behind, the work is in front.** Text always sits on a surface solid enough to read, whatever the lava is doing.
2. **Pastel means purpose.** A colour tells you what kind of thing you are looking at, the same way everywhere (section 6).
3. **Nothing by accident twice.** A control sits where the pictures put it. Where they show it in two places, both do exactly the
   same thing (section 2); anything else has one place.
4. **Panel or window, same thing.** A tool is built once and can live docked at a side or as a window (section 3).
5. **Show the truth.** A number is measured or it is not shown. A control works, or it is dimmed and says why.
6. **Fluid, and never in the way.** Motion follows the hand and can always be interrupted.
7. **Everything by keyboard, everything readable.** Accessibility is part of "done".

## 2. The desktop

```
 10 px from every edge
+--------------------------------------------------------------------------------------+
| mark  App  File Edit View Window Help      (Hive)  sliders wifi vol bell | me pwr  day time |  top bar, 48
+--------------------------------------------------------------------------------------+
      +-----------------------------+                          +---------------------+
      | [icon] Title       -  []  x |                          | Panel title     ... |
      | sidebar | toolbar           |                          | (status pill)       |
      |         | content           |                          | cards               |
      |         |                   |                          |                     |
      +-----------------------------+                          | [Action] [Action]   |
                                                               +---------------------+
                 +------------------------------------------------------------+
                 | :::  ( Search   Super )  | [f][w][t][e][v] | [n][c] | tv |  dock, 60, in the middle
                 +------------------------------------------------------------+
```

- The top bar and the dock are single bars. As they ship they float, with rounded ends; in Edit layout each can be attached to its edge, from side to side and square, and can hide: frosted glass with ink text and icons. The right of the top bar reads, from the left: the one Hive button (a hexagon and its state), Quick settings (two sliders), network, sound, notifications, a hairline, the account, power, and at the end the day and the time. The clock's room does not change with the time; the day is left out below 1500 px. Its icons are 22 px line icons in the bar's ink; text in both bars sits on the bar's centre line.
- Windows, panels and the app drawer are light frosted glass with dark text.
- The dock is as wide as what is in it: every app, the search line, five pinned apps, the open apps that are not pinned (in the order they were opened, after a hairline) and Task View. Panels at a side of the screen are not listed.
- An open app has a short bar under its tile, in the bar's ink; the one in front stands on a light field and has a long bar in the accent (in the bar's ink where the bar is dark).
- **Start is the bottom bar grown tall** (`shell/find.p`, `shell/desk.p`): one sheet, 904 wide, with the search line where it always is, at the bottom. There is no second one. It opens on the live tiles; "All apps" shows every
  app under its group or from A to Z, on pages. As soon as something is typed the line reaches out over the apps beside it and the sheet shows what was found, the best match right above the line and the others above that: Up goes on to
  the next. The chosen one stands large at the right with what can be done with it. A switch is changed in the list, without opening Settings.
- **Live tiles** (`shell/tiles.p`) stand in Start, on the desktop, beside a search result and, three of them, on the sign-in screen. Each is a piece of an app that says what is true now and is used where it stands: tick a line, pause the
  music. Four sizes on one grid: 1 x 1, 2 x 2, 4 x 2 and 4 x 4 cells with 12 between them. "Change tiles" makes them movable: drag, the corner or the keys 1 to 4 for the size, the arrow keys, Delete. Where they are is kept as text the user
  can read, `Interface/tiles.txt`. What a tile says comes from the system or the user's own files, never from anywhere else; one with nothing to say does not move. An app tells its tile with `tile_say` (docs/APPS.md).
  The menu of the desktop hides them all and brings them back.
- An app is in the drawer only when it does something. An icon is drawn for every app in the pictures; Media Player, Music, Weather,
  Mail and the App Store join when they have something behind them.

### Where each control lives

| control | places | what it does |
|---|---|---|
| Network | Wi-Fi in the top bar, the first card of Quick settings | the same state; both open Settings on its Network page |
| Settings | the menu of the NeOS mark; the drawer; Quick settings | all open Settings |
| The clock | the right end of the top bar | opens Calendar; its right-click menu leads to the time settings |
| Lock, restart, power off | power button in the top bar; the menu of the NeOS mark; Lock and Power in Quick settings | the same actions; Power in Quick settings only opens the menu of the top bar |
| Favourites | the favourites row; the dock | the same app: a second press goes to its window |
| Load, memory, tasks | System Monitor in the drawer; the computer's line in Quick settings; the dock's right-click menu | all open System Monitor |
| Messages | the bell in the top bar; under Quick settings while that stands at a side | one list (below) |
| The full process list | Task Manager, also from that panel | |
| Agents | Hive button in the top bar; Hive in the drawer; the Agents card of Quick settings | all open the Hive panel |
| Talking to VEGA | pinned tile; favourites; the line at the bottom of the Hive | all open VEGA's conversation inside the Hive panel |
| Volume | the speaker in the top bar, Quick settings, Settings, Audio Mixer | one value; the mixer adds the sounds of NeOS and mute |

### Quick settings and messages

Quick settings is only as tall as what is in it: network and agents in words, volume and brightness, four switches (Dark, Night light,
Less motion, Contrast), how the computer is doing, and the ways out. The list of messages stands under it, or alone when the bell is
pressed; beside a panel that is already there, never over it.

**The Notification Centre** is that list (`shell/notelist.p`), the cards that pop up (`shell/notepop.p`) and what both show (`shell/notes.p`).
Super+N opens it everywhere. In it, from the top, with nothing shown that is not there:

- **Needs you** is what waits for an answer now. It is worked out, not stored: a line goes when its cause is gone. An agent's question
  has its two answers in the list, a reminder has Done and Later. The bell carries the number of these, in the accent.
- **Happening now** is the file job that runs, with how far it is, Pause and Stop, and the agent at work.
- **Today**, and **Yesterday** or **Earlier** folded at the foot. What finished while the user was busy elsewhere: a file job that took over
  two seconds or failed, an agent that is done while the Hive is closed, a device that wrote or was paired, a screenshot. The newest 48 are
  kept, over a restart too (`/notes` on the drive, outside what an app or an agent can open; `shell/notekeep.p`). A plain dot on the bell
  until they were seen.
- Several from one source are one stack, which opens where it stands. Each can be cleared alone, a stack at once, or all of them.
- A message names the thing and what became of it, then where it is; pressing it opens what it is about. No message for what the
  user just watched happen, and none that asks for attention without a reason.

A card pops up under the bell, beside a docked panel, three at most with the newest on top. It goes after six seconds (Settings: 10 or 30), not
while the pointer is on it; an alarm stays until it is answered. None comes while the list is open.

**Focus** holds cards back: People lets paired devices through that were picked, Silent nobody; alarms and a drive that fails always come. It
ends at a chosen time or by hand, and one card then says how many came from how many. It is on by itself while a film plays or a game has the
screen, unless that is switched off. A right click on a message chooses for its source: pop up, list only or off, its sound, and whether its
words may stand on the sign-in screen. The same is in Settings, System, Notifications.

| Where | How it looks |
|---|---|
| Desktop, Project | a panel 440 or 476 wide in the theme. In Project the messages of the open project come first, "Everything" is one press away |
| The Tablet | a sheet over the screen in two halves, buttons 52 high, a line goes by pushing it aside |
| NeoMedia | a count under the time, not while a film plays; the list and the cards are dark like the shell |
| NeoGames | small cards, and "Notifications" in the menu of a game; the chosen line is white, so a controller can use it (A, X clears, B goes back) |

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
| Personalise and design kit | rose | Change how it looks, with a live preview |

## 4. Spacing, shape and depth

New screens do not place things by hand: they say what they hold and [Lattice](LATTICE.md) spaces them on the scale below.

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
Depth has five levels, and nothing chooses its own shadow: `raise x y w h r level` (`shell/draw2.p`) draws it. Each level has two
shadows, a wide soft one from the room and a tight dark one where the edge meets what is under it.

| level | what | wide shadow: down, blur, strength (of 256) |
|---|---|---|
| 0 | text and rows on a sheet | none |
| 1 | cards, buttons, choices | 2, 6, 34, without the tight one |
| 2 | a window at rest | 6, 20, 66 |
| 3 | the window in use, the bars | 12, 34, 96 |
| 4 | panels, menus, the drawer, the card of setup and sign-in | 18, 48, 120 |

Going up a level is how something says that it is in use. When the drawer opens, the windows behind it get a dark veil.

## 5. Type

Inter for the interface: a neutral face made for screens, matching the mock-ups. Outfit stays in the NeOS wordmark
and the start-up. The sign-in clock is Inter Light, set a twentieth tighter. JetBrains Mono for the terminal and code.

| style | size | weight | used for |
|---|---|---|---|
| caption | 13 | medium | column heads, badges, chips |
| small | 15 | regular | descriptions, menus, status |
| body | 16 | regular | labels, lists, document text |
| control | 16 | medium | buttons, tabs, window titles |
| heading | 20 | medium | card and section headings |
| title | 28 | medium | page and panel titles |
| mono | 15, 18 | regular | code |
| terminal | 13, 15, 18, 22 | regular | the Terminal's four sizes, each cut so that a letter is a whole number of pixels wide |

Nothing below 13. Sentence case everywhere. Left-aligned, except labels under tiles, dialog buttons and sign-in. Columns of numbers
are right-aligned. Text that does not fit ends with an ellipsis, never cut through a letter or drawn outside its box.

## 6. Colour

Code asks for a role, never for a hex value.

### Purpose colours

Eight pastels. **Tint** is the fill of a card, tile or chip, **bar** is for progress and graphs, **ink** is for glyphs and words on the
tint. Ink on tint is 5.4:1 or better in light and 7.2:1 or better in dark.

| purpose | means | tint | bar | ink | dark tint | dark ink |
|---|---|---|---|---|---|---|
| violet | agents, AI, chat | #E8E2F8 | #8E87EC | #5B3FB0 | #352C52 | #C9BBFF |
| blue | network, web, other devices | #D9EAF8 | #5EA5E0 | #1D5C9E | #1F3850 | #A9D2FA |
| green | code, running, healthy | #DAF1E3 | #6DB788 | #1B6B47 | #1D3F30 | #9EE0BD |
| amber | files, storage, documents | #FAE6CC | #E5995D | #8A4B08 | #4A3218 | #FFCB94 |
| rose | media, looks; also power, delete, failure | #F9DAD9 | #DA6E77 | #A3283A | #432A2C | #FFB3B8 |
| slate | the system itself | #D9DFE6 | #7A8796 | #43505F | #323A44 | #C3CEDA |
| teal | sums and measures | #D3EDE7 | #60A496 | #1F5F57 | #1D3D39 | #9FDCD1 |
| yellow | writing | #FCEBC8 | #E4AE47 | #7A5208 | #463613 | #F7D48B |

- One purpose colour per card. A screen may hold several cards of different purposes, but a colour never decorates.
- Colour is never the only sign: a word, a number or an icon says the same thing.
- Agents keep their colour everywhere they appear: Hive card, task list, chat, change history.

### Base roles

| role | light | dark | use |
|---|---|---|---|
| surface | #F7F1F1 | #171615 | content |
| ink | #300F12 | #F5F1EE | text and icons |
| muted | #664850 | #BDB5B0 | secondary text |
| field (`th_field`) | #FEFCFC | #2F2C2A | the fill of buttons and text fields |
| edge (`th_edge`) | #D6C9CC | #4D4844 | the thin edge around them; the outline below in high contrast |
| outline | #9A7F86 | #8C8580 | edges in high contrast, 3:1 or better |
| line | #EBD5DA | #3D3936 | separators, decoration only |
| accent | from the theme | from the theme | the one button that finishes a task, today in the calendar |
| soft accent (`th_soft`) | accent mixed with grey | #A39B96 | focus edges, used space: a muted rose in the red theme by day |
| on bar | #FFFFFF | #FFFFFF | text and icons on the top bar and dock |

Every accent holds white text at 4.5:1 or better: red #C8102E, lava clean #B4471F, marble gold #8A6212, orange #A85A00,
blue #1F66C8, green #1F7A40, violet #7B3FC4, grey #5B6472.

## 7. Icons

Two forms of one family. The graphics card can draw both.

- **Filled**, in its own colours (`icf`): apps, places and files. Solid shapes in two tones of one colour, no outline, on a grid of 96.
- **Line**, in the colour of the words beside it (`ic`): toolbars, bars and controls. Curves on a grid of 20 in
  `tools/lineicons.py`, stroke 1.5, round ends, corners of 2, no straight pieces where a curve belongs. They are baked at each size in its
  `SIZES` and drawn like letters. The top bar uses 20 px, where the strokes fill whole pixels. A new one is a line in `ICONS`; a new size goes into
  `SIZES` and `ic_font`.
- One metaphor, front on, no letters. Sizes: 18 in buttons, 22 to 24 in lists and bars, 32 and up in empty states.
- **App tile** (`tile`, `app_tile`): a square with a corner of a quarter of its size, a soft gradient from light at the top to deeper
  at the bottom, a thin light rim, a small shadow, and the filled icon at 80 % of the size. The same tile in the dock, drawer, search,
  Settings and Task Manager. A window's title shows the filled icon without a tile (`icon`).
- **3D pictures.** Where a glyph has one, its picture is a Blender render in the same purpose pastels (`tools/icons3d`,
  `assets/src/icons3d`, `tile3d` and `icon3d` in `apps/sdk.p`). From 30 px up it sits at nine tenths of a pale frost tile (#FFF8F7,
  edge #E6D3D6, a small rose shadow); in a title bar and on a file's row (24 px and up) it stands alone. A list of places or pages, as at the left
  of Files and Settings, has line icons in the purpose ink instead: at 22 px the pastel pictures measured 1.9 to 2.7:1 on the sheet. A glyph without a picture keeps the flat icon.
  No two apps share a picture: an app in a folder takes a glyph number of its own (100 to 125 so far, below 128), with a drawing in
  `tools/icons3d/icons3.py`, a strip in `assets/src/icons3d/anim` and a line icon in `tools/lineicons.py` for the menus.
- **Icons that move.** Every 3D picture reacts to the pointer with two frames (the folder opens, the gear turns a notch, the
  others turn to face you), in lists and on tiles alike, and a tile also rises 3 px. In the dock an app's picture loops four
  frames, five a second, while it is the window in front. Time is the motion clock. With Reduce motion on, everything stays still.
- **Agents** are characters in the same style, rendered by `tools/icons3d/agents.py`: asleep, idle and working, four frames each.
- In a toolbar, an icon sits before its word. An icon-only button shows its name at once.
- Everything says what it does after two seconds at rest ([TIPS.md](TIPS.md)).
- A new app needs a picture of its own (above) and a purpose. A filled icon, for a glyph with no picture, uses only `fi_box`, `fi_l`, `fi_dot`, `fi_tri`, `fi_arc`
  and `fi_spark`; anything that writes pixels itself is invisible on the graphics card.
- The agent characters and the NeOS mark are illustrations. They keep their own colours.
- **The logo** is one drawing, the flat crimson mark (`assets/src/neos-mark-flat.svg`), always on a pale rounded tile, so that it reads on dark
  glass, on lava and on marble alike. `brand(x, y, k)` draws it: k 0 in a bar (44 x 34), k 1 beside a heading (54 x 42), k 2 on the start menu
  (144 x 110). It stands bare only on a light sheet, as on the drive password. The glass sculpture is the wallpaper, never the logo.
- A menu entry starts with a line icon in the ink colour, in the same place in every menu, so that words line up.

| tile | apps |
|---|---|
| amber | Files (orange folder) |
| yellow | Editor (lines and a pencil), Notes (a ruled sheet with an orange top) |
| blue | Browser (globe), Devices |
| green | Terminal, P-Type Studio (a block that leads to two), Task Manager (checklist), System Monitor (pulse), Jepa Kernel (chip) |
| teal | Calculator |
| violet | VEGA (spark), Audio Mixer (sliders) |
| rose | Images, Calendar, Hive, Personalise, Getting Started (rocket) |
| slate | Settings (gear), Quick settings, Disk Utility |

## 8. Components

| component | rule |
|---|---|
| button | 36 high, radius S, white with a thin edge, icon then label (`btn`, `btni`). At most one accent-filled button per view, for the step that finishes a task |
| field | 36 high, radius S, white with a thin edge; a 2 px soft accent edge when focused. A search field starts with a magnifier (`sfield`) |
| tabs, filters, choices | a grey track with a raised white pill behind the chosen one (`segs`); 2 to 6 choices. Never a red fill |
| list window | places or items at the left, a thin line, then toolbar rows divided by lines, column heads, rows and a footer: Files is the pattern |
| status pill | full radius, small text, a dot and a word: "● Healthy, 8 cores" |
| chip | full radius, caption, purpose tint: "Local", "Cloud" |
| card | radius M, purpose tint or surface, 20 inside: icon or face, name, one line of state, progress |
| progress | 6 px, purpose bar colour, with the number beside it. No number known: no percentage shown |
| graph | thin line in the bar colour with a soft fill, last 60 samples, the current value in words beside it |
| command line | the Terminal stands on the window's own sheet and follows light and dark, never a dark box in a pale window. A command is a grey bar, radius S: folder picture, folder (`~` for home), a sign, the command in green ink, what it is given in ink. The sign is an arrow, or a rose cross when it ended with an error. What it said stands below without a bar; an error has a rose bar 3 px wide before it. The line being typed is the same bar as a field with an accent edge. In the classic view there are no bars and no pictures, only `neo@neos:~$`. A style of the Terminal brings a ground and eight colours of its own for both views |
| list row | 34 to 44 high; selected = a quiet grey, plus a 3 px marker in high contrast |
| column head | small, muted; a press sorts, an arrow shows how |
| settings group | a caption, then one white card with a row per setting (`grp`, `grow`): name and one line of explanation at the left, its one control at the right, thin lines between rows. What belongs to a choice stands in the row of that choice |
| menu | nearly solid, 32 px a row; icon, words, shortcut at the right; the entry under the pointer is lit, one that cannot be used now is pale and says why |
| lifted card | white, thin edge, a soft shadow under it (`lifted`): buttons, quick settings tiles, rows in a panel that open something |
| empty chat | the picture of who listens, one sentence, up to three suggestions that work today. A press fills the field, it sends nothing |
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
| panels, drawer, menus, window frame | 90 to 96 % | blurred backdrop; a window that is not in front may go down to 90 %. Less than that turned grey over dark lava |
| bars | 60 to 75 %, dark tint | white text, 4.5:1 over the brightest lava |

Backdrops are blurred once and reused while nothing behind them moves much. A theme ships only when `tests/test_contrast.py` passes. It also
measures setup, sign-in, the installer and the start-up screens.

### Gradients that help reading

A gradient is there to make text easier to read or to show where the light comes from, which is always above. Both come from one
function, `veil x y w h r (top << 40 | bottom << 24 | colour)`: one colour whose strength runs from the first value to the second.

| where | veil | why |
|---|---|---|
| a window or panel (`sheet_depth`) | the glass colour, weak at the title and strong at the content | the lava shows where only the title is, and is gone where people read |
| a light sheet or card | a warm grey, 0 at the top to 10 % at the bottom | white cards on it get an edge |
| dark glass | white, 10 % at the top to 0 | light from above |
| a filled button | black, 0 to 15 % | it looks pressable, and white on it stays over 6:1 |
| the bars | dark, all over | white text on the brightest lava |
| the whole screen before the desktop | dark, 40 to 75 %, weakest where the card is | nothing competes with the one thing to do |

### Before the desktop

The drive password, the start menu, first-time setup, sign-in, the disk installer and the shut-down screen are one family, made of the
same pieces (`shell/welcome.p`). Back to front: the lava; the shade; a card of dark glass at level 4; a light sheet on it for everything
that is read or typed. **No text stands on the lava itself**, only on the shade, on dark glass or on a sheet. A screen asks one question, has one
filled button at the lower right, and Back at the lower left. A mistake is told next to the field, on a tinted band, and never only by colour.

**Sign-in has two states** (tests/test_tiles.py). At rest: the day, a clock of 260 px and up to three live tiles, in the middle, and "Press any key to sign in" at
the foot. Any key or a click opens it: the wallpaper goes out of focus, the clock gets smaller (132 px), and under it come the picture, the name and the
field, 420 x 60, always the one that is typed in, with an eye that shows what is typed and the arrow that signs in. The key that opened it is the first of the
password. What went wrong stands right under the field. Esc, 30 seconds with nothing typed, or a minute with something, bring the rest back and forget
what was typed. There is no bar: the battery, the network and the power button, which opens Restart and Power off, are small in the upper right corner in both
states. White text needs a wallpaper that steps back: where the writing is white the picture is darkened by nearly half.

The tiles here say how much and when, never what or with whom; what plays can be paused.

**Bedrock and the start-up Terminal** belong to the family. A dark bar at the top carries the logo, the name of the screen and two facts; a
pill at the foot tells the keys that work now. Bedrock: one light sheet with a row per agent (character, name, what it found, a sign), a band
with the verdict, green or amber and always in words, "Check again" and the filled "Start NeOS"; the raw log beside it on dark glass. The
Terminal: tiles of deep, nearly solid colour, the one that has the keyboard outlined in crimson.

Only things that are safe for a stranger to see stand here: no events or file names. Messages are off; switched on in Settings, a card says
which app has something, and its words only for an app whose words the user allowed.

### The pointer

A black arrow with a white edge and a soft shadow, drawn by `tools/cursors.py`: our own shapes, in the manner of macOS. It is the same on
every screen and with every graphics card (`shell/cursor.p`).

| shape | over |
|---|---|
| arrow | everything else, buttons included |
| text mark | a field, a page of text, the terminal |
| hand | a row or link that leads somewhere else |
| two-way arrows | the edges and the corner of a window |
| turning ring | the whole screen, only while NeOS cannot answer |

Whoever draws an area that needs another shape says so with `cur_area x y w h shape`; the last one drawn wins, as with presses.

## 10. Motion and speed

[MOTION.md](MOTION.md) holds the numbers.

- Something visible answers a press within 100 ms (`tests/test_latency.py`). Transitions take 150 to 340 ms.
- Panels, windows and the drawer move on springs, keep their speed when you change your mind, and follow the hand exactly while dragged.
- The lava is slow, takes only the time left over, and drops its own frame rate before anything in front of it stutters.
- What a control shows goes to its new value; it does not jump. Light under the pointer, knobs, pills, marks, tips and menus take
  100 to 260 ms, the first step in the same frame as the press ([MOTION.md](MOTION.md), "What answers the hand").
- Something that arrives by itself moves once and then hangs still: the bell swings, a count grows. Only what is really going on may
  go on moving: the Hive's pill breathes while an agent works.
- After 20 seconds without a touch a slow wave runs along the dock, then every 50. Any touch puts it off again.
- "Reduce motion" removes travel and stops the lava, and everything above with it. Nothing blinks or loops to get attention.

## 11. Words

- Buttons are verbs that say what happens: "Delete 3 files", not "OK". "…" only when more input is needed first.
- One name per thing: Files, Recycle bin, Hive, System Monitor, Task Manager, Personalise, VEGA.
  The window, the drawer, Settings and the text around them use the same name.
  Look is the page in Settings with what most people change; Personalise is the panel with the finer things (panels, solidity, named looks).
- Errors say what happened and what to do next. Empty places say what goes there and offer the action.
- Sentence case everywhere, from the start menu on. No capitals or wide letters for effect, no slogans.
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

## 13a. The Hive: one place for agents and VEGA

Agents and VEGA have one button, one panel and one name, **Hive**. Nothing about them lives anywhere else on the desktop
(the Task Manager keeps a technical Agents tab until the agents run outside the kernel, and it is not where people are sent).

| part | rule |
|---|---|
| top bar | one button with the word Hive. It adds a word only when there is something to say: `working`, `needs you`, `stopped`. It is filled with the accent only for `needs you`. There is no separate VEGA or robot button |
| the switch | top right of the panel, with its state in words beside it (Agents on, Agents off). It is the one switch of docs/RULES.md, rule 5. Off shows a card that says nothing runs |
| a question | comes above everything else as a card with the agent's picture: "Wrench wants to remove an app.", then Deny and Allow. The same card shows in that agent's conversation. Never a tool's code name |
| agents | one row each: picture, name, job, and one word at the right (Resting, Working, Waiting for you, Stopped). A row opens that agent's page |
| what they did | the newest entries of the ledger as sentences ("Gremlin  Ran the self tests."). "See everything" lists them all and says in words whether the record was changed |
| an agent's page | back, picture, name and job, its own switch, its job as one button, what it may do in three lines (on its own, asks you first, never), and its conversation |
| VEGA | the line at the bottom of the first page. What is typed there opens VEGA's conversation. The dock's VEGA tile opens the same conversation in the same panel |

- Words a person would say. Not level, mandate, ledger, chain, tool names or "Local".
- A word is shown only when it differs between rows or over time. A label that is the same everywhere is left out.
- Working is said only while an agent works something out. Awake with nothing to do is Resting.

## 14. Before you merge a screen

- [ ] Spacing, radius, type and colour come from this page; purpose colour matches section 6
- [ ] Looks like the picture, if there is one; a control in two places does the same in both (section 2)
- [ ] Works as a panel and as a window, if it is a tool
- [ ] Every control does something, answers within 100 ms, and has hover, pressed, focus and disabled states
- [ ] Every number is measured
- [ ] On a short panel nothing is cut or covered: rows stand closer or lose their second line, no item goes missing
- [ ] Empty, long-text, many-items and 1280 x 720 looked at, in every theme
- [ ] Contrast, controls, keyboard, layout and frame tests pass

## 15. Built, and still to build

| part | state |
|---|---|
| Filled icons, gradient tiles, purpose colours, Inter, white outlined buttons, raised pills, search fields | built |
| Files as pictured; Settings, Task Manager, Editor, Calculator, Images in the same style; Notes, Calendar, Audio Mixer, Disk Utility | built |
| Floating smoky bars, the drawer and the search in one panel, one sheet of frost per window, the lava lamp | built |
| Hive (agents and VEGA in one panel, section 13a), System Monitor, Devices, JEPA and kernel, Personalise, Quick settings as panels | built |
| Panel to window and back, drag from the side, always on top | built |
| Look changes proposed by agents, tried for 20 seconds, checked, undone (section 13) | built for the values in `apps/look.txt`; purpose colours still to move there |
| Real faces for people and agents, as in the Hive picture | to build: NeOS draws its own characters today |
| Battery level, temperature, fan | to build: needs drivers, and shows no number until then |
| Soda Fluid theme (section 0): pale room, pale frost, light bars, dark writing | built, on every screen; the start-up terminal stays dark |
| The soda glass in the background of Soda Fluid | built (`shell/soda.p`); `SODA_LIVE 0` in `shell/theme.p` shows a painted room in its place |
| Media Player, Music, Weather, Mail, App Store, web search | to build |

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
