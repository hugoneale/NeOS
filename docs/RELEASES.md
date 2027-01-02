# NeOS releases

The whole project split into 17 releases, built one at a time. NeOS 1.0 is release 9. Step numbers such as 4.3 or C.2 are the steps
of [ROADMAP.md](ROADMAP.md); the reasoning behind the order is in the
[NeOS and Engram timeline](https://claude.ai/artifact/HVSrhbZo9TdzUh4w52VztW). The rules every release is held to are in [RULES.md](RULES.md).

**Consolidation ends every release.** A release is finished when its work is merged into `main`, one ISO builds from it, the whole
test suite passes on that ISO, the roadmap and the notes below are updated, and its own test has passed. The next release starts
from that ISO and nothing else.

## Up to NeOS 1.0

| Release | Goes in | Needs | Test that ends it | State |
|---|---|---|---|---|
| 0.5 | The base: desktop, apps, VEGA, scripted agents, installer, sealed drive, in a virtual machine | | 14 test groups on every change | done (PR 43) |
| 1. One base (NeOS 0.6.0) | The four builds that were running, joined: real PC work so far, security from boot up, the learning memory, the 3D desktop. The eight rules as [RULES.md](RULES.md) with a test for each rule testable today | Nothing | One ISO passes every test in a virtual machine, on BIOS and UEFI | done (PR 47): 17 test groups pass on BIOS and UEFI |
| 2. First real boot | USB with hubs and hot plug (4.2), boot from a stick on Hugo's PC at the screen's own resolution (4.3) | Release 1. From Hugo: a USB stick and a photo | Desktop, keyboard, mouse and disk list work on the PC, with a photo and the log | in progress: waiting for the first start on Hugo's PC |
| 3. Model and memory (NeOS 0.7.0) | The language model answering in the booted OS (5.1), model chooses tools (5.2), free look requests (5.8), Engram contracts and memory (E.1, E.2) | Release 1 | A recorded question and answer on the booted OS. A corrected memory changes the answer and keeps its history. Forgetting leaves nothing | done, ahead of release 2, which waits for the PC: 17 test groups pass |
| 4. Apps apart | Remaining apps out of the kernel (3.3), drivers, files and network as services (3.4), one trace format (3.5), agents as separate processes (5.9) | Release 1 | Kill the network service: it restarts and nothing else stops. A misbehaving agent is stopped and the desktop carries on | apps and agents built: twelve apps run as programs, the Terminal among them since NeOS 0.12.0, each agent's task is a process, and since NeOS 0.13.0 the six system panels are programs too, the Hive with VEGA's chat among them. Still inside the desktop: the old browser; the new one is being written as a program |
| 5. Online on the PC | Ordinary HTTPS sites (4.4), wired network then Wi-Fi for the PC's chips (4.5), battery and sleep (4.8), USB mass storage so NeOS installs on and keeps files on a USB drive or a card in a USB reader | Releases 2 and 4 | A web page on the real machine. A wrong or expired certificate is refused | in progress: HTTPS built and tested in a virtual machine, with `fetch` in the Terminal (4.4). The PC's own network chips, battery, sleep and USB storage are separate parts |
| 6. Trusted boot, safe change | Signed boot chain (4.6), optional TPM (4.7), two system slots with trial boot (5.10), signed packages (5.11), loadable modules (5.12) | Release 4 | A changed kernel byte is refused at start. A broken image returns to the old one by itself with files intact | first half done as NeOS 0.8.0, ahead of release 4 (20 test groups pass): signed start, two slots with trial start, signed update, repair from the disc. Second part as NeOS 0.11.0: a damaged slot is mended, signed packages, the network's driver as a loadable module. Third part as NeOS 0.12.0: the drive can be tied to the PC's TPM (emulated TPM only so far), and the sound and USB drivers are modules. Still to come: a real TPM, and graphics, IDE and PS/2 as modules |
| 7. Circuits and Coordinator | Real inputs and a saved ledger (5.3), agent manifests (5.6), circuits, usage log, rule-based router, model only where needed (C.1 to C.4), an agent-drafted driver through the whole path (5.13), cloud bridge built and off (5.7) | Releases 3, 4 and 6 | 50 fixed requests with the share routed correctly reported. No gate can be skipped. A tool outside a manifest is refused. Nothing leaves the machine with the bridge off | first part as NeOS 0.13.0: manifests, circuits with gates, the Coordinator by word rules (46 of 50 fixed requests right, no wrong job), the usage log, real inputs and the ledger on the sealed drive. Still to come: the model where rules do not decide (C.4), the cloud bridge (5.7, waits for Hugo's choice of a service) and a drafted driver that runs (5.13) |
| 8. Self-repair | Signed updates (6.1), snapshots, watchdog and recovery (6.2), installer beside another system (6.3), the compiler inside NeOS (5.14) | Release 6 | Damage the system slot: NeOS recovers by itself and the files are the same | built as NeOS 0.13.0, in the emulator: a damaged slot is mended before sign-in, a watchdog for starts that fail, one snapshot of the home folder (6.2), the installer beside another system (6.3), the compiler inside NeOS (5.14). Signed updates (6.1) came with NeOS 0.8.0. Not yet tried beside a real Windows or Fedora, nor on real hardware |
| 9. NeOS 1.0 | Windows 11 parity list (6.4), fixes from daily use, an outside review of the encryption and boot chain requested | Releases 1 to 8 | A week of daily use on Hugo's PC with no lost data (6.5) | first part built as NeOS 0.14.0, ahead of releases 2 and 5: 27 apps, sound for programs and the new desktop |

Releases 2, 3 and 4 each need only release 1, so they can be built in any order. They are still merged one at a time.

## After 1.0

| Release | Goes in | Needs | Test that ends it | Kind |
|---|---|---|---|---|
| 10. Engram measured | Preferences and task traces (E.3), the weekly score, rungs 0 and 1, Reflex Engine on real signals (5.4, 5.5), JEPA advising the router (C.5) | Release 7 and four weeks of real usage logs | Agreement and calibration reported beside a simple baseline, on days not trained on | Buildable. 5.5 and C.5 may be reported as not helping |
| 11. Second machine | ARM64 desktop, Raspberry Pi 5, one image for both (stage 7) | Release 9. A Pi 5 | The same stick starts the PC and the Pi | Buildable |
| 12. Hive | Shared settings and files that merge, revoking a device, adoption path steps 1, 2, 5, 6 and 7 (stage 8). **Sharing, merging and revoking built ahead of release 11 as part of NeOS 0.13.0, between two virtual machines** | Release 11 | Two real machines changed offline end up the same. A revoked device reads nothing new | Buildable |
| 13. Glasses as a screen | Glasses as display and sensor for a NeOS machine, capture off by default with a visible sign | Release 12. Glasses chosen by Hugo then | The desktop is readable through the glasses | Buildable |
| 14. Grants | Rungs 2 and 3: grants with scope and expiry, automatic demotion, one switch for all agents, JEPA taking over a choice where it won (C.6) | Releases 6, 7 and 10 | A grant expires on time. One undo by Hugo moves the agent down a rung. Zero gates skipped | Buildable |
| 15. P/Neuro simulator | P/Neuro front end and offline simulator (E.5) | Release 10 | A whole pipeline compiles and replays to the same result every time | Buildable |
| 16. One headset | One EEG headset, a personal decoder that can say "not sure", intent events for low-risk actions (E.6, E.7) | Release 15. A headset chosen by Hugo then | Held-out sessions with the false activation rate reported. A lost sensor stops all intents | Open research. May end as "not reliable enough" |
| 17. Act and report | Rung 4, with a budget and a daily summary, renewed by Hugo each time | Release 14 and a long clean record | A grant that is not renewed ends by itself | Buildable |

Worked on beside the releases, joining one only after passing their own check: agents drafting most of a port to new hardware,
native NeOS on open glasses hardware, the JEPA prototype (E.4) and one shared learned state for all agents (C.7), more sensors,
tomography and calibration (E.8). Twin kernels, the install pipeline and the Compute Chain form a later 2.0 line and are not split yet.

## The next two, as Hugo set them (31 December 2026 and 1 January 2027)

| Version | Goes in |
|---|---|
| NeOS 0.16.0 | The shell switcher. Polishing the shells (the desktop, AI and projects, NeoGames). Performance. The P-Type upgrade (Prism). Behind those four, and still open when it went out: ARM64, and the first start on Hugo's own PC |
| NeOS 0.17.0 | A shell for tablets, and the whole shell for films and music: five shells, Desktop, Tablet, Media, Projects and Games. The design put in order in the whole system: even spacing and padding both ways, tests of contrast, colour and translucency on every screen. The first part of Lattice, the one way to lay out and draw every element, in P-Type, as web pages have it: researched, shown, tested, and in use for the top bar, the dock, title bars, menus and Edit layout |
| NeOS 0.18.0 | Major performance upgrades. A performance monitor inside the system that records what the processor, memory, drawing and every program cost, and a new Task Manager on top of it. A new Notification Centre. Moved here from 0.17.0: Settings and the apps on Lattice, so that everything can be edited anywhere and adapts live; more SmartDrivers; a full review of the whole system, names of files longer than 31 letters among it. Also being built for it: the new Terminal, its larger set of commands and a command language; the theme maker, step 1 (colours, theme files, window buttons); tabs, windows and their content that come back after closing; the HP laptop's trackpad, touch screen, F keys and speakers; Paste History, richer copying and dragging between apps; a screenshot tool; privacy mode, then the screen share service with its prompt; the AMD and Intel graphics drivers, switched off on real PCs; a new editor with properties such as colour, shape and size. Added on 2 January 2027: a UK keyboard, then other layouts; the driver for the RTL8125 network chip written again from open code, then the MIT licence; Prism 2, so that a crash names its exact line; the right message when an app does not fit in memory; and, as a test, the first start on Hugo's desktop PC |
| NeOS 0.19.0 | Updates that cannot leave the PC without a system. Bedrock as a basic desktop. Moved here from 0.17.0: PyTorch in NeOS, and AI shared between NeOS computers. Theme maker, step 2: own pictures, icons and sounds. Updates over the internet. More than 8 processor threads. 3D switched on for real AMD chips, if the tests on the HP laptop pass |
| NeOS 0.20.0 | P-Type grows: memory for data that grows and the ready-made building blocks other languages have, good handling of text, a debugger, and a large set of libraries where there are ten small ones now. Two safety ideas from Rattle: functions that state what they need and guarantee, and no forgotten memory or files |
| NeOS 0.21.0 | The Linux twin: a Linux kernel stripped down as far as it goes beside NeOS, so that Linux programs run nearly as its own, and can add to the twin what they need. The connectors and containers for the Windows twin: Windows stays packed and apart until the user activates their own copy. Windows programs in the sealed box going online, and a plan for turning an .exe into P-Type |
| NeOS 0.22.0 | Everyday use: more websites, Discord. The Moon torrent app. Wi-Fi for the HP laptop. Media mode online: film details, connected services, watch history, plugins. Screen recording, which needs a video encoder. Mail, weather, maps and a password keeper |
| NeOS 0.23.0 | Real hardware, touch, RTX cards. The Tablet drawn anew, now that it can be touched: the one in 0.17.0 works and is meant to get much better. The other Wi-Fi chips and Bluetooth. 3D for real Intel chips. A second screen, printers, webcams, deep sleep and real brightness control. The rest of the driver library, and help with unknown hardware. NeOS on ARM64. Real games with Vulkan and DirectX, first through the Linux twin with the RTX card |
| NeOS 0.24.0 | Languages and accessibility |
| NeOS 0.25.0 | A kit for developers and an app store. More than one user on a computer |
| NeOS 0.26.0 | VEGA and the agents, saved layouts. Summarise and explain on every right-click. The rest of SpotPrompt: moving things by asking, changing how Start works, the "under the hood" map. Cores and specialists people build themselves, with models from Hugging Face |
| NeOS 0.27.0 | A public test, and then 1.0. Before 1.0: encryption that holds against quantum computers (roadmap 4.6), the outside check, and the HP laptop moved from Fedora to NeOS as the week of daily use |

What 0.20.0 and 0.21.0 hold was set by Hugo on 1 January 2027. On 2 January 2027 Hugo agreed to the
places of 24 things that had no version; they are in the rows from 0.18.0 on. NeOS on M-series Macs and fully native games come after 1.0. What moved from 0.17.0 to 0.18.0 and 0.19.0 was proposed on 2 January 2027, when 0.17.0 was ready. How the rest is spread over 0.19.0 and 0.22.0 to 0.27.0 is a proposal and
may change.

## Working assumptions

Hugo has not yet answered the five decisions at the end of the timeline. Until he does: the eight rules stand as written, the
Coordinator proposes changes in autonomy and Hugo grants them, a rung needs four weeks of clean logs, the cloud bridge never carries
Engram memories or brain signals, and nothing outside the four running builds starts before release 2 has passed.

## Notes by release

### Five modes, and everything in its place: NeOS 0.17.0

* **The Tablet**, the fifth mode: the same apps as on the desktop, still open, laid out for a finger. One fills the screen or two stand side by
  side with a handle between them, a home page has every app, the dock has large tiles with names, and a keyboard on the screen types
  where the real one would. Going back, every window is where it was ([MODES.md](MODES.md), "The Tablet").
* **NeoMedia**, the shell of the mode Media: every film, show and song of this PC on the whole screen, for the keys, a mouse or
  a controller. It finds them in Videos and Music by itself, goes on where you stopped, shows subtitles and chapters, goes on to the next
  episode, plays albums with their covers, and searches as you write ([MEDIA.md](MEDIA.md), "NeoMedia"). Nothing it does leaves the PC.
* **The five modes** are Desktop, Tablet, Media, Project and Games, in this order in the list and on the keys 1 to 5.
* **The desktop rests.** With nobody at the keys or the pointer, NeOS draws only what changed and lets the processor halt: in QEMU about 28% of
  one processor instead of 100%, and about half while the pointer moves ([DEPTH.md](DEPTH.md), "When nothing needs drawing").
* **Lattice**, the new way to lay things out, as web pages have it: the top bar, the dock, title bars, menus and Edit layout use it. They keep their
  spacing at every size, bars attach and hide, title bars and menus can be edited, and a layout someone made is kept over a restart
  ([LATTICE.md](LATTICE.md)).
* **Even spacing, and words that read.** About 35 places in Settings, All apps, search, the top bar and the apps had words too close to an edge,
  a row out of line or a gap of its own. Words stand in the middle of buttons, fields and tabs, and the X in the middle of the red Close
  button. Tests measure spacing and contrast on every screen, and spacing in every packaged app on a large and a small display
  ([LATTICE.md](LATTICE.md), "The tests of spacing").
* **The true speed, and a steady pointer.** How fast the processor counts is measured with several clocks and checked against the battery clock:
  on PCs without the old timer chip animations ran too fast. The pointer no longer flickers while the picture under it is drawn again.
* **New pictures** for the Browser, a small Earth with a ring around it, and for VEGA.
* **Put right.** The three buttons of a window with tabs that fills the screen answer to the mouse. Files finds room for everything in a
  narrow window. The small icons in Settings and the Browser are their own again: a heart stood where the arrow of a drop-down
  list belongs. The pointer is an arrow right after signing in. The desktop goes on when a USB stick is pulled out during a copy, and the half copied file is gone at once. When `pc`
  refuses a program, the Terminal says why.
* **Not in it.** Settings and the apps on Lattice, more SmartDrivers and the full review, which are in 0.18.0; PyTorch and AI shared between
  NeOS computers, which are in 0.19.0. No touch screen and no real controller was tried; a driver for touch screens is planned for 0.23.0.

### The shells and the switcher: NeOS 0.16.0

Three places beside the desktop, one press apart, and everything a little faster.

* **The shell switcher.** The logo in the top left corner, or Super+Space, goes between the desktop, Games, Films and music, and AI and
  projects. Two of the three stay ready with everything as it was left and cost only their memory ([MODES.md](MODES.md)).
* **AI and projects.** A project is a folder, drawn as a plant: branches are folders, leaves are notes, tasks and files. What is to do
  next, the helpers with their one switch, and VEGA to ask.
* **NeoGames.** The eight games on the whole screen with their own pictures, a library with search, the scores, a page for each game. A
  game plays inside it with a menu, several can be open at once, and the ones that are not in front stand still. A controller works
  everywhere in it. Cards, tiles and fields grow with the screen, on the desktop too.
* **Films and music** is one page that opens Music, Video and Photos on the desktop. Its own shell is drawn and not built.
* **Copy and paste everywhere.** One line of text for every app and the desktop: select all, copy, cut, paste. The clipboard history on
  Super+V keeps what was copied, with pinned texts; emoji, letters with marks, the euro and the pound on Super and full stop.
* **Speed and memory.** A desktop picture takes half the time it did; 24 MB less memory in use after the start; faster corners and
  straight runs in P-Type's drawing library.
* **Put right.** In the seven games up, down, left and right were exchanged: up went left. The clock of a game ran on while it was out
  of sight.
* **Not in it.** ARM64, and anything tried with a real controller or on a real PC.

### Everything side by side, joined: NeOS 0.15.0

One update that joins what fourteen builds made since 0.14.0, and gives the system room to grow.

* **A larger system slot.** The start partition is 32 MiB (65,536 sectors, clusters of 8) and each of its two slots holds
  12,288,000 bytes, twice what it was. A drive set up before keeps its slots of 6,144,000 bytes: an update or a repair that does not
  fit is refused before anything is written, and says that NeOS has to be installed anew on this drive
  ([INSTALL.md](INSTALL.md)). *Before this release the build checked against 6,291,456 bytes, a little more
  than a slot really held; it now checks the slot itself.*
* **Start and search.** The dock's field grows into Start: pinned apps, what was used last, All apps in groups. The search finds apps,
  settings, files, people and what stands in files, understands what a thing is for ("make the letters bigger"), and does what is
  asked in plain words ("i want a timer for 5 minutes"), only after Enter, all on this computer ([SEARCH.md](SEARCH.md)).
* **The desktop.** Tiles that show the day, what the agents do, music, notes and the clock; a new sign-in screen; the dark look
  Charcoal; small movements when nobody is there; "Change this" on every part of the desktop, in words too; Organise in Files, which
  shows what it would move before it moves it and can take it back ([DESIGN.md](DESIGN.md), [MOTION.md](MOTION.md)).
* **Tabs.** Files, the Text Editor, Settings and the Browser keep several things open in one window, along the top or down the side,
  with groups ([TABS.md](TABS.md)). The Terminal has its new look.
* **Tooltips everywhere.** Two seconds at rest on any control says what it does ([TIPS.md](TIPS.md)). They wait until the pointer has
  moved since the last press or key.
* **The Browser** in its new frame, with today's page layouts, forms and developer tools ([BROWSER.md](BROWSER.md)).
* **Windows programs** can ask for input, take arguments, single keys and the functions of `math.h` ([WINAPPS.md](WINAPPS.md)).
* **The model on this computer** runs beside the desktop instead of in it, gives memory back when it is short, and a fault in it ends the
  model and not NeOS ([MEMORY.md](MEMORY.md)). **SmartDrivers**: the network driver learns one setting inside fixed limits and undoes
  what does not help ([SMART.md](SMART.md)).
* **What the join settled.** The whole name of a file, typed into the search, opens that file; an app whose purpose the word touched
  stood before it. The simulator's check 38 is "Change this", 36 the sign-in screen: two builds had taken 36. Program files may be
  4 MiB everywhere. The tabs' row functions are named `tbr_`, the tiles' `tl_`.
* **Not in it.** ARM64, and everything in the table above.

### The apps, sound and the new desktop: NeOS 0.14.0

The release that joins what many builds made side by side since 0.13.0: the apps a PC is expected to bring, sound for programs,
and the desktop as Hugo chose it from the redesign pictures ("all seven, step by step"). It is the first part of the Windows 11
parity list (6.4) of release 9, and it closes two steps that were still open: the bridge to online models (5.7, built and off)
and the compiler inside NeOS (5.14).

* **Apps.** 27 apps come as programs in folders of their own (`pkg/`), outside the kernel and with only the rights their
  `app.txt` names: Clock, Sticky Notes, Reminders, Contacts, Dictionary; Writer, Sheets, Slides, PDF Reader, Fonts; Paint and
  Photos; Music, Video and Recorder; Solitaire, Spider, FreeCell, Hearts, Mahjong, Minesweeper, Chess and Games; Zip, USB drive
  and Backup; and Lantern, the game the groundwork for games is tested with. The Browser, Program Check and the box for Windows
  programs are programs of the image. Files opens a file in the app that claims its ending ([APPS.md](APPS.md)).
* **Settings.** The whole plan: Home and 14 places, 101 pages. What works today is live, what another app or panel does opens
  there, and what waits for a later release is greyed out and says so.
* **The Browser.** Pages with scripts: a JavaScript engine of NeOS's own, the page as scripts see it, `fetch`, what a site
  keeps, and the questions a page may ask. Today's page styles, real form fields, staying signed in, developer tools, and
  sound and films in pages ([BROWSER.md](BROWSER.md)). A program file may now be 4 MiB.
* **The desktop.** Menus on the right button and the menu key, a Look page in Settings, the new Files, the dock with pinned and
  running apps, All apps in groups, one search for apps, settings, files and what is inside them, and files carried with the
  mouse ([DESIGN.md](DESIGN.md)). The search's last row hands what was typed to the Browser; Enter never takes it by itself.
  Print Screen saves a picture, a picture can be the wallpaper, and what shows time passing goes by the real clock.
* **Sound and pictures for programs.** A program with the right `sn` plays through the sound service, and Recorder alone may
  hear the microphone (`mi`). Music plays MP3, MP2, WAV, FLAC, Ogg Vorbis and M4A; Video plays MPEG-1 and MP4
  ([MEDIA.md](MEDIA.md)). A game gets a fast picture, the whole screen, controllers, held keys and sound with little delay
  ([GAMES.md](GAMES.md)).
* **Also joined.** The bridge to Claude, OpenAI or Google Gemini with the user's own key, off until it is turned on, every
  message shown first; `pc` as a process inside NeOS; Linux beside NeOS from files on the sealed drive (Twin Core); search
  inside files; Backup to a second drive.
* **What the join settled.** Many builds had taken the same numbers. One registry now holds them: the rights (next free bit
  4194304), app numbers, drawing kinds, system calls 40 to 55, events (10 the right button, 11 and 12 carrying, 13 a game's
  frame), key 216 for the menu key (209 is Print Screen), sound requests (6 to 12 for programs, 13 to 15 the desktop's), the
  cells of a program's own state, and line icon 60 for "take care" (78 is cut). A new file in a fresh simulator is `NEW`
  (`tools/shotlib.py`) in every test, because the typefaces hold the numbers behind the pictures.
* **Repairs found while joining.** The mixer kept its "a poll is running" mark when more was queued than a low-delay stream
  wanted, and then never polled again: no sound from a game, Music, Video or Recorder. The page dots of All apps were smaller
  than a control may be, which showed only with every app in the image. Backup's engine was missing from two simulator builds.
  A panel made to fault on purpose was never found asleep on a slow machine once ticks went by the real clock, so the fault
  never came; a program marked for it is now sent nothing more that wakes it. Ctrl+Tab skipped an app that shows only on a
  card of All apps. A .zip opened from the search came up in the Editor. Recorder stopped playing a recording early by as
  much as it had started late.
* **Size.** Built with P-Type's smaller code (P-Type pull request 17, on P-Type's main) the system is 5,942,856 bytes of the
  6,144,000 a slot holds, and the next release needs a larger slot. The
  image ends at 196.2 MiB in memory, far below the 384 MiB the build allows.
* **Not in it.** ARM64 (release 11) is ready on top of this release and comes later; the 3D icons for the newer apps, shared tabs, the new
  Start, and typing into Windows programs come in the one after.

### Memory at start-up: NeOS 0.13.1

A small release between two larger ones, so that the next P-Type and the many apps that follow do not stop a small PC from starting.

* **What was wrong.** A static is part of the image, and the boot loader has to find room for the whole image in one piece before
  NeOS runs. The image of 0.13.0 ends at 378.8 MiB in memory. An installed NeOS on a UEFI PC with 512 MB starts only while that
  is below about 388.5 MiB (measured with OVMF and GRUB): the memory is there, but the firmware and GRUB hold pieces of it. The
  next P-Type places the statics 10 MiB higher, and the room for many more apps adds 40 MiB.
* **What changed.** The 18 largest buffers (238 MiB: Argon2id's memory, the language model's two caches, the desktop's file store,
  the fields of the lava look, the room behind the glass, the picture NeBoot's screens keep) are named in `kernel/LATE` and are no
  longer in the image. `late_init` (`kernel/late.p`) takes each from the frame allocator right after paging is up and fills it with
  zeros, as a static is. `tools/latemem.py` makes the change in the joined source of the full image; the files that own the
  buffers are as they were, and the simulator, NeBoot alone, the installer and the programs are built as before. The image now
  ends at 140.5 MiB ([KERNEL.md](KERNEL.md), K2).
* **Kept from coming back.** `tools/build-os.sh` ends with `tools/imgend.py`: the build stops when an image ends above 384 MiB,
  and says where a large buffer belongs.
* **Not changed.** NeOS needs as much memory to run as before; this is about where it lies when the boot loader looks for room.
  The seven buffers a graphics card reads by address, the drive of a start from the disc (`DISK`, which the boot loader fills)
  and the frame allocator's own map stay in the image. A program's statics on first touch are still to come.
* **Five repairs.** A font holds 144 letters, and a byte past them read a size and a place from outside the font. Start's preview
  of a recent file draws the file's first bytes, so a file that is no plain text could stop the whole system; such a byte is now
  drawn as "?" (`glyph_ok`, `boot/gfx.p`). And a window that is closing leaves the list of what runs at once: after "Force Quit
  All" in System Resources & Tasks the closed windows stayed listed until the list's next turn. And the mixer takes out of the
  card's ring what the card has played (`mix_poll`, `kernel/mixer.p`): the ring is a third of a second long, and when the sound
  service woke late the card played the end of the last sound again. Now that is silence. And the fade between NeBoot's screens
  is stretched on a slow machine by the time a whole round takes (`xfade_pace`, `shell/motion.p`); it was timed by the step that
  shows a frame alone, so on an emulator the fade was over after its first frame. And pairing: the device that says yes second
  closes the connection the moment it has sent its yes, and the one that said yes first asked "are there bytes?" and then "is it
  still connected?" (`ln_compare`, `boot/link.p`). When the yes and the close came in between the two questions it gave up, and
  one device had stored the pairing and the other had not. It now asks the other way round; the reader of web pages
  (`kernel/tls.p`) had the same order and could lose the last piece of a page, and asks once more before it calls it the end.
  `tests/test_sharing.py` pairs eight times with a device that hangs up at once: 5 of the first 8 failed before.
* **Tests.** `iso`, `uefi` and `install` (a 512 MB UEFI PC, 41 checks) are the ones that would fail for the memory. Tests that no
  group ran now have one: `windows`, `desktop`, `beside` and `neboot` are new, and `services` also runs the Wi-Fi test (45 groups).
  Two of them failed on GitHub the first time they ran there, for causes older than this release: the NeBoot test pressed Esc
  after NeOS had started and expected the menu, which only a slow machine gives (the test now reaches the menu on a fresh
  start), and the sounds test heard the echo that the mixer no longer makes. The test of NeBoot's fade passed by counting the
  blinking caret; it now watches from before the key press and counts only frames that lie between the two screens.

### Releases 4, 7, 8 and 12, and the new look: NeOS 0.13.0

Nine pieces built side by side were joined here, each after passing its own checks, and the system panels were moved out of the
desktop on top of them.

* **The new look** (PRs 67 and 80): the wallpaper is one twisted strip of glass, path traced, with soda that has a real surface and
  moves at its true speed; no bubbles. Start-up, sign in, lock, shut down and restart are films over the live background, with
  sound. Any accent colour tints the whole system, every look has a light and a dark room, and with "Colours follow sound" the
  colours rise and fall with what NeOS plays (no microphone). The top bar is reworked and Getting Started opens in the middle
  ([GPU.md](GPU.md)).
* **The six system panels are programs of their own** (roadmap 3.3): Quick settings, Jepa and kernel, Personalise, System Resources
  & Tasks, Devices, and the Hive with the conversations with VEGA and the agents. A panel keeps nothing: it reads what it shows
  from the desktop and asks the desktop for every change, and the desktop takes only what is there (a device of the list, a file
  that is one of the conversations, an entry of the record that exists, a line of at most 200 bytes). The new right `av` lets
  Jepa and kernel see the agents and change nothing. A panel that faults leaves "Open again" in its place
  ([PROGRAMS.md](PROGRAMS.md), `tests/test_panels.py`, 48 checks in the started system).
* **Agent teams** (release 7, PR 85): each agent's mandate and tools come from a manifest, a job is a circuit of fixed steps with
  gates only Allow passes, word rules pick the circuit or ask back, and every job, step and question is in a readable log on the
  sealed drive. Wrench and Sparkplug read the kernel's own tables, and Quack names the function a forced kernel stop happened in
  ([CIRCUITS.md](CIRCUITS.md)).
* **Work traces** (roadmap E.3, PR 86): off until VEGA is told "notice my work". App names, file names and times, never contents
  and nothing off the machine. A guess at the next step is scored against two simple guesses on steps it had not seen, shown and
  never acted on ([ENGRAM.md](ENGRAM.md)).
* **A full drive, and self-repair** (roadmap 6.2, PR 81): settings, the account and paired devices are still saved when the drive is
  full, a file that does not fit leaves the old version whole, and the bell says what is not saved. A damaged system slot is
  mended before sign-in, the boot loader counts starts that never reach the first screen and falls back after two, and one
  snapshot of the home folder can be put back (`restore`, or "Put my files back" in Bedrock; [STORAGE.md](STORAGE.md)).
* **Installing beside another system** (roadmap 6.3, PR 90): into free space that is there already. Everything outside NeOS's
  space stays byte for byte the same, and while installing the kernel refuses any write outside it ([INSTALL.md](INSTALL.md)).
* **The compiler inside NeOS** (roadmap 5.14, PR 87): `pc source result` in the Terminal runs P-Type's own compiler as a process
  with no window and no right. NeOS compiles its own kernel to the same 1,754,106 bytes as the build machine. `import` and
  `export` move files over a transfer drive. With it NeOS reads where its statics are from its own start code.
* **Sharing between devices** (release 12, PR 89): after both say so, two paired NeOS machines have the same `Shared` folder and
  the same look. Changes made apart are merged (both versions of a file changed on both are kept), and a lost device is revoked
  ([DEVICES.md](DEVICES.md)). Two virtual machines on one cable so far.
* **Twin Core, steps T1 to T5** (PR 84 at its first green head): a hypervisor for AMD processors in the kernel image the tests
  start, in which an unchanged Linux starts, uses a drive NeOS gave it and serves a page to NeOS and to nothing else
  ([TWIN.md](TWIN.md)). It is not in the desktop image yet.
* **Room on the volume:** twenty programs take 1.5 MB in `/apps`, and on a 2 MiB volume the sharing test lost its index over a
  restart because its save no longer fitted. A volume now takes the whole drive: 3.9 MiB when NeOS is started from the disc,
  16 MiB on a test drive. An installed NeOS always had its whole partition.
* **Where two pieces met:** the full-drive work and the sound and TPM work had taken the same six system cells (the full-drive
  ones moved to 44 to 49); the Terminal's three new commands needed five desk calls once the Terminal was a program; two tests
  clicked the bell where it stood before the top bar was reworked.
* **Tests:** 41 groups run on every change. New: `panels`, `work`, `full-drive`, `snapshot`, `sharing`, `twin`, `twin-linux`,
  `circuits`, `compiler`.
* **Size:** the system file is 5,226,722 bytes, 12 KB under what the compiler allows. The next P-Type lifts that to 15 MiB and
  goes in after this release; the browser, the room for many more apps, Windows programs, pictures, music, documents and the
  newer Twin Core wait for it.
* **Still to come:** release 2 (the first start on Hugo's PC) and with it the real-hardware half of releases 5, 6 and 8.

### Releases 4 and 6, third part: NeOS 0.12.0

* **The Terminal is a program of its own** (roadmap 3.3): it runs in ring 3 like the eleven apps before it, so a fault in it closes
  its window and nothing else. Its commands that change the system (lock, sleep, restart, `fetch`, `update`, `services crash`,
  `modules`, `tpm`) go through the desktop, which lets the one program with the new right `tm` set one value for each and nothing
  else; `look`, `devices` and `chat` are run by the desktop, which hands back the lines to print. `crash this` makes the Terminal
  itself fail: its window offers to open it again (`tests/test_programs.py`). Rule 7's test now also holds that only this program
  can ask for a page ([PROGRAMS.md](PROGRAMS.md)).
* **Programs answer sooner:** the desktop waits one tick for a program's first request after a key or a click and shows its new
  picture in the same round. In the emulator a Terminal command shows after about 2 seconds, where it took about 8 when the
  Terminal first ran outside. A window now keeps 128 waiting events, so fast typing is not lost.
* **The drive tied to this PC** (roadmap 4.7, PR 78): after `tpm on` in the Terminal the drive's key is made, from the next start
  on, from the password and a secret the PC's TPM gives only to an unchanged start; `tpm off` undoes it. It is off until asked
  for, asks for a recovery key first, and needs a TPM 2.0 and a start through UEFI. Tested with an emulated TPM, both kinds of interface, not on a real one yet
  (`tests/test_tpm.py`, [SECURITY.md](SECURITY.md)).
* **USB and sound outside the kernel** (roadmap 3.4 and 5.12, PR 79): all of USB (controllers, hubs, keyboards, pointers, drives)
  is one process and sound another. Each is started only when the machine has such a device, is started again when it ends, and
  can be taken out and loaded while NeOS runs (`modules out sound`, `modules in usb`, `services crash usb`, and `sound` to hear the
  chime). NeOS run from a USB stick keeps its USB driver. A drive outlives the driver: `tests/test_os_usb.py` ends the service
  while NeOS writes to the stick it runs from ([SERVICES.md](SERVICES.md), [MODULES.md](MODULES.md)). Still in the kernel: PS/2,
  legacy IDE and graphics.
* **P-Type Studio** (PR 77, merged after NeOS 0.11.0): the five screens of P-Type's own Studio as an app, which shows how the
  compiler stands and changes nothing. It runs as a program outside the desktop. Programs now carry only the strings they can
  show, which halves the room they take on the drive.
* **Two engines that are in no image yet**, tested on the build machine in a new group, `engines`: the page engine of the new
  browser (HTML, CSS, layout and drawing; `tests/test_web.py`) and decoders for WAV, FLAC, MP3 and Ogg Vorbis, held against
  ffmpeg and against 800 damaged files (`tests/test_sound_files.py`, [MEDIA.md](MEDIA.md)).
* **Tests:** the battery test's stand-in laptop sent a charge and its state as two bytes that could be read apart; the state now
  closes the message. With the Terminal's program added, the 2 MiB test drive was nearly full and the bell said so, which the
  battery picture counted as red; smaller programs cured it. 32 groups run on every change.
* **Still to come:** VEGA's chat and the system panels as programs (release 4); a real TPM, and graphics, IDE and PS/2 as modules
  (release 6); the browser, music and video as apps.

### Release 6, second part: NeOS 0.11.0

* **NeOS mends a damaged system slot** (PR 73): when one of the two system slots is damaged, the drive starts from the other one and
  NeOS rewrites the damaged one from it after sign-in. The user's files are not touched. With both damaged, the disc is needed.
* **Signed packages** (roadmap 5.11, PR 75): one format and one check for apps, drivers, models and agents. The signature, the
  payload's hash and every field are checked before anything runs, and a program gets the rights its signed heading names and no
  others (`kernel/pkg.p`, `tools/mkpkg.py`, `tests/test_kernel.py`). Nothing installs a package from files or the network yet.
* **The recovery key test** failed now and then on slow machines: it waited 8 seconds after a wrong password, and until NeOS has
  judged one password the page takes no other. The system now says on the debug console when it is done, and the test waits for that.
* **Drivers that load when needed** (roadmap 5.12, first part, PR 76): the network's driver is a module. It is started only when the
  machine has a network adapter, and can be taken out and put back while NeOS runs (`modules`, `modules out`, `modules in` in the
  Terminal; `tests/test_modules.py`, `tests/test_os_modules.py`, [MODULES.md](MODULES.md)). USB, sound, graphics and IDE are still
  inside the kernel, and a driver cannot be handed over as a file yet.
* **Connections after a driver restart**: they could fail right after the network's process was started again (NeOS 0.10.0 and
  before), because it gave out the same local ports from the start each time. They now start at a different place each time.
* **Still to come in release 6:** TPM, and the other drivers as modules.

### Release 5, first part: NeOS 0.10.0

Joined on top of NeOS 0.9.0, all tested in QEMU; none of it has run on the real PC yet.

* **HTTPS** (roadmap 4.4): certificate chains checked up to roots NeOS carries, host name and dates checked; `fetch <address>`
  in the Terminal. A wrong or expired certificate is refused (`tests/test_tls.py`, `tests/test_https.py`, `tests/test_os_fetch.py`).
* **Battery and sleep** (4.8): the firmware's power tables read by NeOS's own interpreter; battery, mains, lid and sleep
  (`tests/test_aml.py`, `tests/test_battery.py`).
* **USB drives**: NeOS installs on and keeps files on a USB drive or a card in a USB reader.
* **The PC's wired network chip** (4.5, RTL8125): the driver runs in the network service. Tested against a stand-in only,
  because no emulator has this chip.
* **Kernel memory checks**: one routine checks every range a program hands to the kernel; a program's stack and mmap area start
  at a random page.
* **Still to come:** Wi-Fi (waits for the PC's start-up log to name the chip), and the ending test on the real machine.

### Release 4: NeOS 0.9.0

* **The network as a service** (roadmap 3.4, first part): the adapter's driver and the whole stack run in a process of their own
  outside the kernel. The kernel gives it its adapter and nothing else, and starts it again when it ends: about 0.1 s later the
  network works again, and nothing else has stopped. `tests/test_services.py` does that on four adapters, twice each, with a
  connection open; `tests/test_os_services.py` does it in the booted desktop from the Terminal (`services crash`).
  [SERVICES.md](SERVICES.md) says what a driver out there can and cannot do. Rule 7 gains two checks.
* **One report format** (roadmap 3.5): a service that ends and a kernel that stops now leave the same kind of report in
  `/home/neo/Reports` as a program that dies. A stopped kernel puts what stopped it into one sector of the drive outside the file
  system, without the registers, and the next start turns it into the report (`tests/test_reports.py`, [REPORTS.md](REPORTS.md)).
* **Disk controllers as a service** (roadmap 3.4, second part): the virtio-blk, AHCI and NVMe drivers run in a second process,
  which holds the controllers and no key. When it ends in the middle of a request the kernel waits for the new one and asks
  again: `tests/test_os_disk.py` writes a file while the service is ended three times, and every block is right, also after a
  restart. A stopped kernel still leaves its record on such a drive: it keeps the drivers for that one moment and writes the
  sector itself (`tests/test_reports.py nvme`).
* **The file system as a service** (roadmap 3.4, third part): NeFS and the calls on paths run in a third process. The drive's
  key stays in the kernel, which unseals single blocks for it. When the service ends, the kernel's side mounts again, reopens
  the open files where they were and asks again; the same test ends it three times while a file is written. In QEMU a write
  through the whole chain takes about 1.8 times as long as inside the kernel.
* **Apps as programs** (roadmap 3.3 and 5.9): ten apps (Calculator, Mixer, Disk Utility, Calendar, Notes, Editor, Files, Task Manager, Image Viewer, Settings) run as ring 3 programs and ask the desktop through system call 21, each request checked against the rights the program was started with. Each agent's task is a process that the harness stops when it fails, runs on or keeps asking (`tests/test_programs.py`). Still inside the desktop: Terminal, browser, VEGA's chat and the system panels; the agents' tools and the model.
* **Drive layout:** the asset pack has 16 MiB of room (Bedrock at sector 32784, the volume at 32912).
* **Not yet:** IDE, USB, input and sound are still in the kernel. The agents do not write reports in the common format yet.

### Release 6, first half: NeOS 0.8.0

Joined ahead of release 4, because it was built, green and does not depend on the apps being apart.

* **Safe updates** (PR 48): an installed drive has two system slots; a new system gets one trial start and the drive returns to the old one by itself when that start is not confirmed after sign-in (`tests/test_slots.py`). NeOS writes a signed update into the other slot with the Terminal command `update` (`tests/test_update.py`); the package drive must be SATA, NVMe or IDE for now. The disc can repair NeOS on a drive and keep the files (`tests/test_repair.py`).
* Rule 2 gains these as enforcement; signed packages stay open.
* **Not in it:** the look update. Hugo asked for a new background shape (one glass strip across the screen with the fluid moving inside), so the Soda Fluid theme, icon pack and file-moving window wait for that.

### Release 3: NeOS 0.7.0

Built before release 2 closes, which the list allows: releases 2, 3 and 4 each need only release 1, and release 2 waits for the
first start on Hugo's PC. The two small fixes of release 2 ride along.

* **Habits** (PR 45): behind a switch, NeOS notices which app follows which and guesses the next, scored against a simple baseline. The guess is not shown or acted on.
* **Looks from plain words** (PR 51, roadmap 5.8): a look is grown from eight numbers and asked for in words; 215 words understood (`tests/test_look_words.py`).
* **Engram contracts** (PR 54, roadmap E.1, with P-Language PR 14): types for time, confidence, provenance and epistemic status; a value without a source or a confidence does not compile (`tests/test_contracts.py`).
* **The model and the agents** (PR 58, roadmap 5.1 and 5.2): VEGA answers with the model from the ISO through GRUB; in the Agents tab the model proposes a tool and the user allows it. It was right for 16 of 20 fixed requests and a simple word match for 18, so by rule 8 it only proposes (`tests/test_agent_model.py`).
* **Its ending test.** A question and the model's answer were recorded on the OS started from the ISO (`tests/test_iso_model.py`, 5.9 s a step emulated; it needs the model file and most of an hour, so it is run by hand, not on every change). A corrected memory changes the answer and keeps its history, and a forgotten one is gone from the file with its older versions (`tests/test_engram.py`, on every change).
* **Not in it:** the new look. The Soda Fluid theme (PR 55), the pastel 3D icon pack (PR 56) and the file-moving window (PR 57) are built and wait for Hugo to see them; they are joined as one look update after this release. The model has not run on a real processor yet.

### Release 2 (in progress)

* **Processor guards** (security, 8c13cc8): SMEP, SMAP and UMIP are switched on where the processor has them (`tests/test_kernel.py`).
* **Boot module table** (found by the security work): it had room for 8 modules, not the 16 it promised, so a ninth would have written past it. Now 16.
* Waiting for the first start of the 0.6.0 disc on Hugo's PC from a USB stick: [REAL-PC.md](REAL-PC.md).

### Release 1: NeOS 0.6.0

One tree and one ISO with the four builds that were running, and the rules. Tests: 17 groups on every change (0.5 had 14).

* **Rules.** [RULES.md](RULES.md) and `tests/test_rules.py`: 28 checks, and 8 open points printed with them. New in the system:
  one switch that stops every agent, in the gateway every agent call passes. Pausing all agents in the Agents panel turns it on.
* **Real PCs** (PR 46). USB hubs of any depth and plugging in and out, devices on every PCI bus, a timer that does not need the old
  PC timer, and a third boot menu entry that shows the start-up log and a hardware list. `tests/test_realpc.py` starts the ISO as a
  USB stick on an emulated PC shaped like Hugo's. Not yet run on a real PC: that is release 2.
* **Signed start** (PR 48). On an installed drive a changed system file is refused at start, on BIOS, UEFI and Secure Boot
  (`tests/test_signed.py`, [SECURITY.md](SECURITY.md)). The disc itself is not checked. A build without `NEOS_KEYS` signs with a
  throwaway development key.
* **Learning memory** (PR 45). VEGA keeps what it is told on the sealed drive, with its source and date, and uses it; a memory can be
  listed, corrected with its history kept, forgotten, or switched off (`tests/test_engram.py`, [ENGRAM.md](ENGRAM.md)).
* **3D desktop, first part** (PR 49). A window lifts off the others when picked up, with a deeper shadow, and the background slows
  while a window is dragged, behind a full-screen window and on a slow machine (`tests/test_scene.py`). The plasma look is not in it.
* **Join order used**, lowest layer first: real PCs, learning memory, signed start, 3D desktop. Conflicts: two, both in text
  (README and roadmap), both sides kept.
* **Waiting for later releases**, already built on their own branches: the wired network driver for the PC's Realtek RTL8125, never
  run on the real chip (PR 50, release 5); the processor guards SMEP, SMAP and UMIP (release 2); looks changed from plain words (release 3).
