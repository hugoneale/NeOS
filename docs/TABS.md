# Tabs

The Browser, Files, the Text Editor, Settings and the Terminal keep several things open in one window, as tabs. There is one system for all of them,
and it behaves as Chrome's does. The row stands in the title bar and belongs to the desktop, so it is the same in every app and still
moves when a program hangs. Checked by `tests/test_tabs.py` (the simulator) and `tests/test_tabs_os.py` (the booted system).

## With the mouse

| Do | Result |
|---|---|
| The plus after the last tab, or the menu's New tab beside this | A new tab |
| Press a tab | It shows. It is in front from the moment the button goes down |
| Its cross, or the middle button anywhere on it | It closes. The others keep their width until the pointer leaves the row, so the next cross comes under the pointer |
| Drag it along the row | The others make room. It stays in the row until it is pulled out of it |
| Pull it out of the row | It becomes a window under the pointer, with what it showed, and hangs there until it is let go |
| Drag it, or a window's only tab, over another row of the same app | It goes in there, and shows before it is let go. Pulled out again it is a window again |
| Hold a tab of the Terminal over the left or right half of a window of it | That half lights up, and let go the tab comes in beside the one that shows. *Put beside this one* in its menu does the same |
| Escape while dragging | Everything is as it was |
| Ctrl or Shift with a press | Several tabs are chosen. They are dragged, pinned, grouped and closed together |
| Rest on a tab | Its whole name, and its folder or address |
| Drag files over a tab | The tab shows, and the files can be dropped in it |
| Right button on a tab | New, duplicate, move to a new window, pin, group, close, close the others or those to the right, reopen |
| Double-click the empty part of the row | Maximise or restore, as on any title bar |
| The arrow before the window's buttons | Every tab in a list. Typing searches names, folders and addresses; Enter or a click shows one |

A window holds 32 tabs. They grow narrower as there are more. A pinned tab is only its picture and stands at the left.
A window that fills the screen has its three buttons at the end of the row. A text without a file is called by its first words.

A site can have its own picture on its tab. A small loudspeaker marks a tab that plays sound, a point one that is not saved, a ring one
that is loading. A green point says that what ran in the tab while another one showed has ended, a rose one that it failed. They go when
the tab is shown.

## At the side

Each app with tabs has its own choice: along the top, or below each other in a column at the left. The button before the window's own
buttons changes it, in every one of them. It is also made in Settings under *System*, *Windows and desktops*, where *Every app* sets all of
them at once, or with *Tabs at the side* and *Tabs on top* in the app's View menu, a tab's menu or the title bar's. All windows
of the app follow at once, new ones open so, and it is kept after a restart. All that is said above holds in the column too: a tab is
pulled out of it and into another one.

| Part | What it does |
|---|---|
| The first button | Folds the column to the pictures (58 pixels instead of 264) and opens it |
| *Search tabs* | Leaves the tabs whose name, folder or address has what is typed. Enter shows the first, Escape ends it |
| The plus | A new tab |
| Pinned tabs | Four to a row, above the others |
| A group | Its name with the number of its tabs, and a line in its colour beside them |
| *Reopen the closed tab* | As Ctrl+Shift+T |

A list that is too long rolls with the wheel, and by itself to the tab in front. A window narrower than 760 pixels folds the column; one
narrower than 440 shows the row on top.

## Groups

Choose a group in a tab's menu. A group has a name, one of eight colours and, if you like, one of sixteen pictures, and a line under its tabs in that colour.

- Press its name to fold it away and to open it. The tab in front is never folded away: the next one outside the group comes forward.
- Drag its name to move the whole group, along the row, into a window of its own or into another window.
- A tab dragged between two tabs of a group joins it; dragged out of it, it leaves.
- The right button on its name opens a box: its name, its colour, its picture (pressed again it goes), a new tab in it, ungroup, move to a new window, close.

## With the keys

| Keys | Result |
|---|---|
| Ctrl+T, Ctrl+W | A new tab, close this one. The last tab closes the window |
| Ctrl+Shift+T | Reopen the tab closed last, at its place, as it was. The last 32 are kept. Tabs closed in one go come back in one go, a closed window with all it had |
| Ctrl+Tab, Ctrl+Shift+Tab, Ctrl+Page Down, Ctrl+Page Up | The next tab, the one before |
| Ctrl+1 to Ctrl+8, Ctrl+9 | That tab, the last tab |
| Ctrl+Shift+Page Up, Page Down | Move this tab along the row |
| Ctrl+N, Ctrl+Shift+W | Another window, close the window |
| F6, Shift+F6 | Go round the controls, the tabs among them; Enter presses. Ctrl+Tab does this in a window with one tab |

## What goes along with a tab

| App | A new tab | What moves with it |
|---|---|---|
| Browser | Its first page | The page, where it was read to, what was typed, back and forward, private or not, and the cookies of its site |
| Files | Home | The folder, back and forward, the selection, the view, a search |
| Text Editor | An empty text | The text with what is not saved yet, the caret, the selection |
| Terminal | The folder of the one that shows | What was said and typed, the folder, the history, both halves when it is split |
| Settings | Home | The page and a search. Never a password that was being typed, nor the recovery key |

Text that is not saved is never lost by moving a tab. Closing one with such text asks first, and closing a window asks for each.

## What comes back

Nothing has to be saved for it: open an app again, or restart, and it is as it was. Settings, System, Windows and desktops, "Persistence
after closure" says how much:

| | An app that was closed is opened again | The computer starts again |
|---|---|---|
| Always (as it comes) | Its tabs and what was in them, the same one in front, where the window stood | Every window, on its desktop |
| After a restart | It begins empty | Every window, on its desktop |
| Never | It begins empty | Nothing, and nothing stays on the drive |

What comes back is what the table above says, text that was never saved included. A command that ran in the Terminal is over; what it said
is there. A file is read again as it is now; one that is gone leaves its tab empty. The power may go at any moment: what
was typed up to about three seconds before is there. A change is written once the keys have rested for 2.5 seconds, after 12 at the latest.

Apps without tabs do the same with what they show: Writer, Sheets, Slides and Paint with work that was not saved, Notes, Calendar,
Calculator, the Viewer, Photos, PDF Reader, Music and Video (they do not play by themselves), Zip, Dictionary, Contacts, Reminders, Clock and
Fonts. So shutting down asks about unsaved work only where it would be lost: with "Never", with a full drive, or without one. What can be undone is not kept. Text or a picture that was given up at the question (*Discard*) does not come back.

**Never kept:** a private Browser tab, what stands in a password field, a page's cookies with the page, the recovery key and passwords in
Settings. Clearing the Browser's history also takes what was closed there. Games, panels and programs from outside NeOS do not come back.

Underneath: `shell/session.p` asks the app for the bytes of each tab that changed and keeps up to 6 MiB of them; when that is full the one
closed longest ago goes. Tabs that come back sleep until they are shown. `shell/sesskeep.p` writes them to `/session` on the sealed drive, which no app, agent
or backup of the home folder reads: first the new pieces, then the list of them under another name, then that takes the old one's place, so
a power cut leaves the one or the other, whole. Each piece and the list carry a sum. If a start stops while the windows come back, the next
one does not open them by itself: each app has its tabs when it is opened.

An app with tabs answers wish 10 through `apps/tabs.p`: `ap_keep` leaves out what has no place on the drive, `ap_file` says which numbers in
it are files. An app without tabs has one function that names what it keeps, `<prefix>_kept(win)` in `pkg/` ([APPS.md](APPS.md)); the same lines write and
read (`apps/keep.p`). Tests: `tests/test_session.py`, `tests/test_session_apps.py` (simulator), `tests/test_session_web.py` (what the Browser hands over, and what never), `tests/test_os_session.py` (the whole system, with the power cut).

## Underneath

The desktop owns the row (`shell/tabs.p` the records, `tabrow.p` how it is laid out and drawn, `tabhand.p` what the pointer and the keys
do, `tabside.p` the column at the side, the list of all tabs and the sites' pictures). What is in a tab belongs to its app, which knows it by a number from 0 to 31. The desktop sends these wishes: show, close, new, pack
and let go, take, pack and keep, and pack for later (10: what is to be read after a restart, with files as paths). The app answers with the names of its tabs and with bytes. `prog/desk.txt` has the calls a program
makes (`ts_...`), and event 14 brings it the wishes (`docs/PROGRAMS.md`).

With tabs at the side the app gets a window that is narrower and begins further right: the desktop takes the column's width off what it
tells the app and adds it to where it draws and to where a click fell. No app has a line for it. An app may ask how the tabs stand and
change it (`tk_vert`), and give a tab a picture of its own (`tk_site`, 32 by 32 pixels with how solid each is).

An app is written as if it had one document. `apps/tabs.p` keeps the others for it. It needs six short functions: pack what it has into
bytes, unpack them, start afresh, say whether something is unsaved, say its name, ask before closing. The Browser has its own end
(`apps/webtab.p`), because its page is too large to be packed at every change of tab.

A tab that goes to another window is packed by its app, stored by the desktop, and handed only to a window of the same app. The desktop
does not read it. If the app cannot take it, or does not answer in 20 seconds, the tab goes back to where it was.

An app may lay a ground of its own under its window (`ts_paper`, a colour and how solid it is); the tab in front takes that colour too. It
may also ask for buttons of its own in the row (`ts_own` in `shell/tabs.p`), as the Terminal does for its styles and its split.

## Not as in Chrome

- A page's scripts start anew when its tab is shown again or moves to another window, and a film or sound in it stops. What a script
  kept for the session does not come along.
- Two Browser windows are two programs. Each keeps the cookies it has, and the one that writes them to the drive last wins.
- A page larger than 1.5 MiB is asked for again after its tab moved to another window.
