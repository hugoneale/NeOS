# apps/

Apps are compact P-Type on the SDK in `sdk.p`. `apps/PARTS` is the build order; `apps.p` forwards the shell's calls to each app
by its id. `docs/APPS.md` explains the SDK.

| Job | Files | Test |
|---|---|---|
| One app | `calc.p calendar.p disk.p editor.p files.p mixer.p notes.p settings.p studio.p taskmgr.p terminal.p viewer.p` | `tests/test_apps.py` |
| Settings: its pages, places and what waits | `settings.map` (the plan), `gensettings.py`, `setpages.p`, `settings.p` ("The plan behind Settings" in `docs/APPS.md`) | `tests/test_settings.py` |
| Files and its jobs (copy, move, bin, undo) | `files.p fileop.p`, `.zip` files in `pkg/zip` | `tests/test_fileop.py`, `tests/test_zip.py`, whole system `tests/test_os_files.py` |
| An app's end of the tabs | `tabs.p`, room for them `tabbig.p tabsmall.p`, the Browser's own `webtab.p` (`docs/TABS.md`) | `tests/test_tabs.py` |
| What an app without tabs keeps | `keep.p` and the app's `_kept` (`docs/APPS.md`) | `tests/test_session_apps.py` |
| Organise: files into folders | `organise.p sorting.p` (`sorting_none.p` where it is left out) | `tests/test_organise.py`, `tests/test_sorting.py`, whole system `tests/test_os_sorting.py` |
| Search inside files | `seek.p` (`seek_none.p` where it is left out) | `tests/test_seek.py`, whole system `tests/test_os_seek.py` |
| SDK, dispatch, the apps' file tree | `sdk.p apps.p vfs.p prog.p tasks.p` | `tests/test_apps.py`, `tests/test_vfs.py` |
| The line of text every app types into: caret, selection, Ctrl+A, C, X and V, letters of UTF-8 | `line.p` ("Text and letters" in `docs/APPS.md`) | `tests/test_line.py`, `tests/test_emoji.py` |
| Panels (docked windows the bars open) | `panels.p` | `tests/test_apps.py`, `tests/test_controls.py` |
| Looks from numbers and words | `look.p gene.p bywords.p look.txt lookwords.txt` (`docs/LOOK.md`) | `tests/test_look_words.py`, `tests/test_change.py` |
| Engram memory, habits, contracts, chats | `engram.p habits.p contracts.p chat.p` (`docs/ENGRAM.md`) | `tests/test_engram.py`, `tests/test_contracts.py` |
| Paired devices, panel side | `link.p` (`docs/DEVICES.md`) | `tests/test_devices.py` |
| Program Check, and what the user allows a Windows program | `pe.p check.p perm.p` (`docs/WINAPPS.md`) | `tests/test_apps.py`, `tests/test_pe.py` |
| Pictures | `pic.p viewer.p` | `tests/test_pic.py` |
| Page engine | `webdom.p webfld.p webcss.p webfx.p weblay.p webdraw.p` (`webgen.p` is generated) | `tests/test_web.py` |
| JavaScript of pages | `jsread.p jsmake.p jsrun.p jsbig.p jslib.p jstext.p jsre.p jsdate.p jsnum.p jsheap.p`; the page as scripts see it: `page1.js` to `page5.js jsdom.p webjs.p`; its names in `tools/js_lib.txt`, `tools/js_page.txt` | `tests/test_js.py` |
| Sound and films in pages | `webav.p webroom.p` with `media/` | `tests/test_av.py` (seconds) |
| The Browser's window | `web.p webbar.p webhome.p webtab.p webshelf.p webjar.p webkeep.p webwin.p webdev.p` | `tests/test_browserbar.py`, `tests/test_page.py` (seconds), `tests/test_browser.py 1` to `5` (boots) |

Adding or changing an app touches, in order: its `.p` file, its words in `strings.txt` (`KEY|text`, turned into P-Type by
`gentexts.py`), `apps/PARTS` and `apps.p` for a new one, and a line in `prog/PROGS` if it runs as a program outside the kernel.
Every control also needs its tooltip: a line in `tips/` or `pkg/<name>/tips.txt` (`docs/TIPS.md`, checked by `tests/test_tips.py`).
`strings.txt` is 30 KB and every branch edits it: search for your keys, add lines next to your app's, and read nothing else of it.

The Terminal's commands: a line in `cmds.txt` and a function `cm_<name>` in `cm_files.p`, `cm_text.p`, `cm_num.p` or `cm_sys.p`; `neosh.p` is the
language around them; `tests/test_commands.py` (simulator, 10 s), `docs/COMMANDS.md` is generated (`tools/gencmds.py doc`).

`panels.p`, `webcss.p` and `terminal.p` are 40 to 50 KB each. Find the function with `git grep -n '^fn '` and read that range.
