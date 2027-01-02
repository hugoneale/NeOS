# shell/

The desktop. Almost all of it runs in the simulator (`tools/build_sim.sh` makes `build/neos-sim`), so most changes can be tested
in seconds without a virtual machine. `docs/DESIGN.md` is the rule book for how anything looks; read the section you need.

| Job | Files | Test |
|---|---|---|
| F1 to F12, the keys for sound and light | `fkeys.p` (`docs/TOUCH.md`) | `tests/test_fkeys.py` |
| Windows: move, resize, focus, session state | `wm.p input.p` (`docs/WINDOWS.md`) | `tests/test_windows.py`, `tests/test_shell.sh` |
| Snapping, Alt+Tab, Task View, virtual desktops | `snap.p switch.p` | `tests/test_windows.py` |
| Tabs in the title bar | `tabs.p tabrow.p tabhand.p`, at the side `tabside.p`, the app's end `apps/tabs.p` (`docs/TABS.md`) | `tests/test_tabs.py`, whole system `tests/test_tabs_os.py` |
| What comes back after closing and after a restart | `session.p`, its files on the drive `sesskeep.p`, the apps' end `apps/tabs.p` and `apps/keep.p` (`docs/TABS.md`) | `tests/test_session.py`, `tests/test_session_apps.py`, whole system `tests/test_os_session.py` |
| The menu of the right button, for the shell and every app | `ctx.p`, `ctx_*` in `apps/sdk.p` (`docs/WINDOWS.md`) | `tests/test_menus.py` |
| "Change this": a wish in words for the part pointed at | `change.p`, `apps/bywords.p` (`docs/LOOK.md`) | `tests/test_change.py` |
| Lattice: layout, its motion, Edit layout, contrast on glass. **A new screen is laid out with it** | `lattice.p`, `latmove.p`, `latedit.p`, `latui.p`, `ground.p` (`docs/LATTICE.md`) | `tests/test_lattice.py`, `tests/test_edit_layout.py`, `tests/test_ground.py` |
| The two bars | `ui.p desk.p` | `tests/test_ux.py`, `tests/test_layout.py` |
| Files, text and pictures carried with the mouse, the middle button | `carry.p` (`docs/APPS.md`) | `tests/test_carry.py`, `tests/test_drag.py` |
| Start: all apps and search | `find.p`, its sheet in `desk.p` | `tests/test_ux.py`, `tests/test_controls.py`, `tests/test_pkg.py` |
| What the search understands: people, meaning, things to do (docs/SEARCH.md) | `smart.p`, words in `apps/smart.txt` | `tests/test_smart.py`, `tests/test_rules.py` |
| Privacy mode (the eye at the top left, Super+Shift+P) | `apps/priv.p`, the covers in `apps/sdk.p` and `apps/prog.p` (`docs/PRIVACY.md`) | `tests/test_privacy.py`, whole system `tests/test_privacy_os.py` |
| The screen for a program that shows or records it | `apps/share.p` (`docs/SHARE.md`) | `tests/test_privacy.py --only sharing`, whole system `tests/test_share_os.py` |
| Paste History (Super+V) and the emoji keyboard (Super and full stop) | `clips.p emoji.p`, pictures `clippic.p`, saved by `clipkeep.p` (`docs/WINDOWS.md`) | `tests/test_clips.py`, `tests/test_emoji.py`, whole system `tests/test_os_clips.py` |
| Screenshots (Print Screen): taking them, the card and pictures on top, drawing on them | `snip.p`, `snipcard.p`, `snipmark.p`, memory `snipmem_*.p`, saving `shot.p` (`docs/WINDOWS.md`) | `tests/test_snip.py`, `tests/test_shot.py`, whole system `tests/test_os_snip.py` |
| The Notification Centre: what it keeps, the list, the cards and Focus, on the drive | `notes.p`, `notelist.p`, `notepop.p`, `notekeep.p` (`docs/DESIGN.md`, "Quick settings and messages") | `tests/test_notes.py`, `tests/test_ux.py`, `tests/test_hive.py` |
| Live tiles, in Start, on the desktop and at sign-in | `tiles.p` | `tests/test_tiles.py` |
| Setup and sign-in | `welcome.p` | `tests/test_tiles.py`, `tests/test_flow.py`, `tests/test_contrast.py` |
| Rules every control follows | `ux.p` | `tests/test_ux.py`, `tests/test_controls.py` |
| Tooltips after two seconds: every control has words in `tips/` | `tip.p` (`docs/TIPS.md`) | `tests/test_tips.py` |
| Materials, themes, icons, pointer | `theme.p glass.p icons.p draw2.p cursor.p` (`docs/LOOK.md`) | `tests/test_contrast.py`, `tests/test_frame.py` |
| Live backgrounds | `lava.p fluid.p liquid.p scene.p` (`docs/DEPTH.md`) | `tests/test_fluid.py`, `tests/test_scene.py` |
| When a picture is drawn and when the processor rests | `scene.p` (`rs_want`), `host_nap` in `boot/os.p` (`docs/DEPTH.md`) | `tests/test_os_rest.py` |
| Motion | `motion.p` (`docs/MOTION.md`) | `tests/test_motion.py` |
| The small motions of controls, dock, bell and clock | `live.p` (`docs/MOTION.md`, "What answers the hand") | `tests/test_idle.py` |
| What drivers learned: the file on the drive, the switch, "forget" (full image only, docs/SMART.md) | `smartdrv.p` | `tests/test_os_smartdrv.py` |
| Saving to the drive (full image only) | `persist.p pstbump.p` | `tests/test_os.py` |
| Backup onto a sealed USB drive (docs/BACKUP.md): the engine, its sealing, its place in the desktop, the NeOS image's side | `backup.p backupc.p backupd.p backup_os.p` | `tests/test_backup.py`, `tests/test_backup_app.py` (seconds), `tests/test_os_backup.py` |
| Programs and agents as processes (full image only) | `usrwin.p deskcalls.p agentproc.p agentui.p` (`docs/PROGRAMS.md`) | `tests/test_programs.py`, `tests/test_os_agents.py` |
| Reports of what went wrong | `report.p` (`docs/REPORTS.md`) | `tests/test_reports.py` |

- `text.p` is generated by `tools/gentext.py`. Add or change words there.
- `agentui_stub.p` stands in for `agentui.p` where there are no agents (simulator, NeBoot alone).
- Most files here are compact P-Type; the build lowers them into `build/`. `tools/build-os.sh` and `tools/build_sim.sh` each list
  them, so a new file goes into both.
- The panels the bars open are in `apps/panels.p`, not here.
