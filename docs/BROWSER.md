# The Browser

The Browser shows pages from the web in a NeOS window. It is written in P-Type like the rest of NeOS, and it is a program outside
the kernel with three rights: to ask the desktop for a page, to show a picture and to be heard ([PROGRAMS.md](PROGRAMS.md)). It has no files, no settings and no reach
into other windows, because a page is written by strangers.

## The parts

| Part | File | What it does |
|---|---|---|
| Names | `tools/genweb.py`, `apps/webgen.p` | tag, attribute, property and colour names as numbers; the 250 named characters; the default style sheet (`apps/web.css`) |
| Tree | `apps/webdom.p` | reads HTML into a tree of up to 24,000 nodes: tags that close themselves or each other, entities, UTF-8 mapped to the glyphs NeOS has, `<script>` and `<style>` bodies kept apart |
| Styles | `apps/webcss.p`, `apps/webmore.p` | reads CSS: selectors by type, class, id and attribute, `:is()`, `:where()`, `:not()`, `:has()` with one part, `:nth-child()`; `@media`; `var()`, `calc()`, `min()`, `max()`, `clamp()`; colours in every notation; the cascade by weight and order; the old attributes (`bgcolor`, `align`, `width`, `<font>`, `<center>`) |
| What styles add | `apps/webfx.p` | `::before` and `::after` with their texts, `attr()` and counters; `:hover`, `:focus` and `:focus-within`; shadows, a colour for each edge and the small arrows made of edges, dots where a line is cut off, `object-fit`, bars that stay in sight (`position: sticky`) |
| Boxes | `apps/webbox.p` | blocks and the margins between them, boxes at the side (`float`), rows and columns that share their room (flex), grids, boxes moved or taken out of the page (`position`), what a box hides at its edge |
| Lines and tables | `apps/weblay.p` | lines of text broken at words in the desktop's fonts; lists with marks and numbers; tables with cells sized by what is in them; `<pre>`; `<br>` and `<hr>` |
| Fields | `apps/webfld.p` | what is typed into the fields of a form and where the caret is, lists to choose from, tick boxes, sliders, and how each is drawn |
| Drawing | `apps/webdraw.p` | backgrounds, borders, rounded corners, see-through colours and boxes, text, underlines; finds the link under a click and the place a `#name` points to |
| Pictures | `apps/webpics.p`, `apps/pic.p`, `apps/picx.p`, `apps/svg.p` | PNG, JPEG, GIF, WebP and SVG, colours that run into each other (gradients), pictures behind boxes; made at the size they are shown, and only when they come into view where nothing has to be fetched |
| JavaScript | `apps/js*.p`, `tools/js_lib.txt` | the engine: reads scripts (`jsread.p`), turns them into code of its own (`jsmake.p`) and runs that (`jsrun.p`); numbers, memory, texts, patterns, dates and the objects every script expects |
| The page for scripts | `apps/page1.js` to `page5.js`, `apps/jsdom.p`, `apps/webjs.p`, `tools/js_page.txt` | the tree, events, styles, forms, `fetch` and the rest as scripts see them; mostly JavaScript that the engine itself runs, over a few functions in P-Type |
| Between scripts and window | `apps/webwin.p` | when scripts get their turn, what they ask of the network, where they go, what a site keeps, the questions of `alert()` and its like, and the clicks and keys that go to them |
| What stays | `apps/webkeep.p` | cookies with an end and what sites store, put away on the drive |
| Tools | `apps/webdev.p` | the console, the page as a tree, the network |
| Around the page | `apps/webbar.p` | the bar with the address and what it offers, the bookmarks, the menu, the downloads, the panel at the side |
| Its own pages | `apps/webhome.p` | what a new tab shows, the private tab, the settings; the pictures of the sites |
| Window | `apps/web.p`, `prog/browser.p` | asking and following (a site may send the reader on up to five times), chunked answers, the pages before and after, scrolling, the words shown when a page cannot be fetched |

## The window

![A page, with the tabs down the side](img/browser-side.png)

| Part | What it does |
|---|---|
| Back, forward, load again (stop while a page is on its way), home | Home shows the first page; back from there returns |
| The address | Shows the site darker than the rest and leaves `https://` out until it is pressed. The star at its end keeps the page |
| Side panel | Bookmarks or history beside the page; in a window narrower than 700 pixels over it |
| Downloads (Ctrl+J) | What was saved since the Browser was opened, and how much has come of what is on its way |
| The three dots | New tab, window and private tab; history, downloads, bookmarks; zoom; find, save, tabs down the side, tools, settings |
| The row of bookmarks | Those in no folder, then the folders; what has no room is behind the arrow at the end. Shown when there are any, unless turned off |

**While one types** the address goes on by itself to the name of a site that begins that way, from bookmarks and history; Backspace takes that
away. The list below has open tabs with those letters, then bookmarks and history (what begins with it before what has it in the
middle), then a search for the words. Up and Down choose, Enter opens, the arrow to the right takes what was added. Nothing typed leaves the
machine before Enter.

**A new tab** shows a search field, ten bookmarks as tiles (or some places to begin with) and the last six sites that were read. It is drawn by the
Browser itself and asks nothing of the web.

**A site's picture** is asked for once each time the Browser runs, when a page of the site is there and nothing else is wanted: the one its
page names (`<link rel=icon>`), else `/favicon.ico`. PNG, JPEG, GIF, WebP, SVG and `.ico` are read, in the Browser's program like every picture of a
page. Until there is one, a letter on a colour stands for the site. Those of the bookmarks are kept with the cookies in `/etc/browser.jar`,
so that opening the Browser asks no site for anything.

## Keys

Ctrl+T, W and Tab are the tabs' (docs/TABS.md). Ctrl+H the history, Ctrl+Shift+O the bookmarks, Ctrl+J the downloads, Ctrl+D the star, Ctrl+N another window.

Ctrl+L goes to the address bar; what is typed takes the place of the address there. Enter asks for the page. Space moves a screen down, Shift+Space a screen up, the arrows a little,
Home to the top. Backspace goes to the page before. Ctrl+R asks again. A click on a link follows it; a click on a field gives it the keys.

## Files

What cannot be shown as a page, and what a site marks as an attachment, is offered with its name and size; the button or Ctrl+S saves
it in Downloads. Ctrl+S on a page saves the page. A picture opened by its own address is shown. The Browser still has no folder: the
desktop writes the file, only into Downloads, never over one that is there (the second is called `name-2`), and once for each key or
click given to the Browser's window. A file may be 8 MiB; one that arrived only in part is not saved.

## From the search

The last row of the search over the dock, "Search the web", hands what was typed to the Browser: an address is opened, words are
looked for. It is never the row Enter takes by itself: the row that is chosen when typing begins is the first thing found on the machine, or VEGA, because
what was typed may be a question for her or a file's name, and it leaves the machine only when the person chooses the web row (with the arrows and Enter, or a click). Words typed into the Browser's own address bar are looked for the same way. The search page is DuckDuckGo's plain one, which
needs no scripts; it is one line in `tools/genweb.py`.

## Tabs

The row, its keys, groups and dragging are the desktop's, the same in every app: `docs/TABS.md`. A window holds up to 32. A link that asks
for a window of its own (`target="_blank"`) gets a tab, and what the app drawer hands over opens in a new one when a page is open.

The page engine holds one page, the one that is shown. A tab that is not shown is put aside (`apps/webtab.p`) with its page as it came, its
style sheets, its history, what was typed and how far it was read, and is laid out again from that. Its pictures are asked for again,
because the desktop's room for pictures is shared by all windows. A page still on its way when its tab was left is asked for again when the
tab is shown; a form that was sent is not, and the tab says that the site did not answer. A tab that goes to another window takes the same
with it, and the cookies of its jar.

## Looking for words

Ctrl+F opens a field over the page; opened again, or after Ctrl+A, what is typed takes the place of the words in it. What is typed there is marked wherever it stands, capitals or not, and the page moves to the first
place from where one was reading; Enter goes on, Shift+Enter back, Esc closes it. Words that change their look halfway (one of them
bold) are not found as one.

## Larger and smaller

Ctrl+= (or Ctrl++) and Ctrl+- show pages larger and smaller, 50 to 250 percent, Ctrl+0 as they are; it stays from page to page until the
Browser is closed. Boxes and pictures follow in steps, words take the nearest of the desktop's fonts, so they do not grow at every step.

## Bookmarks, history and private tabs

Ctrl+D or the star at the end of the address keeps the page as a bookmark and opens a small box for its name and its folder; a folder is
made by writing its name. The same box takes the bookmark out. Ctrl+H and Ctrl+Shift+O open the panel with the history and the bookmarks,
where each line can be taken out; the settings clear the history. Both are plain text in the folder Browser of the home folder
(`Bookmarks.txt`, `History.txt`: address, tab, title, and for a bookmark in a folder another tab and its name), 32 KiB each; the
oldest lines give way. The Browser cannot name a file: the desktop writes those two for it (`apps/webshelf.p`, `ud_web_shelve`). Two
Browser windows each have the list as it was when they opened, and the one that writes last wins.

Ctrl+Shift+N opens a private tab, which says what it does. What is opened there does not go into the history, and its cookies are apart from the
others' and are forgotten when the last private tab is closed. A bookmark made there is kept, as is a file saved there. The sites
themselves, and the network, see the same as from any other tab.

## Forms

Fields look as the page's styles say, and stand where Chromium puts them. A press puts the caret where it is; the arrows, Home and End
move it, Shift with them selects, Ctrl+A selects all, Ctrl+C, Ctrl+X and Ctrl+V go through the clipboard every program shares. A text
area breaks its lines and moves with the caret. A list opens with a press, the space bar or Enter; the arrows, a letter or a press take a row, Esc closes
it. The arrows change numbers and sliders by their step. Tab goes from field to field, Enter in a field of one line sends the form. On a
page with scripts the scripts hear of each key, change, copy and paste, and may stop it. Text up to 32 KiB a page, 64 fields.

## Signing in, and cookies

A form that says so is sent in the body of the request (POST), with the address of its site as the origin, at most 64 KiB; more
than that is not sent at all. A site that sends the reader on after it is asked without the form, unless it answers 307 or 308.
Going back to such a page, or fetching it again, asks for its address without the form.

Cookies are how a site knows who signed in (`apps/webjar.p`). Those that a site gave an end in time, and what
sites store (`localStorage`), are still there when the Browser is opened again, so one stays signed in where one asked for that; the others
are forgotten when it is closed. What stays is put away by the desktop in one file on the sealed drive (`/etc/browser.jar`,
`apps/webkeep.p`, `ud_web_sites`) that no folder shows and no other program can ask for, a second after it changed; private tabs leave
nothing in it. The settings list the sites, let go of one or of all of them, and turn the keeping off. A cookie goes back only to the host that set it, or to the hosts of one site
when the host named its site. A page's pictures and style sheets carry them only when they come from the page's own site, and only
pages can leave them, so a third party's picture cannot follow anyone from site to site. A form or a link on another site carries
what the site allowed with `SameSite`; a site that said nothing gets `Lax`. Which endings are shared by many sites (co.uk) is
guessed from their length, not looked up: under an ending such as github.io, one person's site can set a cookie another's receives.
Up to 240 cookies of 4 KiB are kept, and the one set longest ago gives way.

The kernel writes the request. It takes the cookies, the origin and the fields from the Browser only as visible ASCII
(`ud_web_add` in `shell/deskcalls.p`), so no page can add a line of its own to a request.

A connection to a site stays open for 10 seconds after an answer, and the next request to the same site takes it, so a page and what
belongs to it need one greeting instead of one each (`kernel/https.p`). A request that must not arrive twice takes such a connection
only within 3 seconds and is never sent again by itself. Answers may come packed (gzip); the Browser's program unpacks them
(`apps/gz.p`), not the kernel, up to the 3 MiB a page may have.

## Pages with scripts

A page's scripts run in an engine written for NeOS. It knows the language as it was in 2023 (classes, generators, `async`, optional
chaining, private fields, modules with `import()`, import maps and top-level `await`, `BigInt`, labelled patterns with looks behind, proxies, typed arrays), and pages find what they mostly use: the tree and
its events, `innerHTML`, custom elements and shadow roots, `MutationObserver`, `ResizeObserver` and `IntersectionObserver`, `fetch` and
`XMLHttpRequest`, `FormData`, `URL`, timers, `requestAnimationFrame`, `history`, `localStorage`, `getComputedStyle`, `matchMedia`,
`crypto.getRandomValues`, `structuredClone`, `TextDecoder`, `Blob`. The large libraries React 18 and 19, Vue 3, AngularJS, jQuery and D3 run on
it unchanged, and what they build is the same as in Chromium.

A script holds up nothing but its page: it gets its turns between the keys and clicks of the window, and one that will not end is
stopped after a while; the page stays as it is and its scripts are over. The memory of the scripts, 48 MiB, is only taken when the first
page with scripts opens. Scripts nested or calling themselves too deeply get the error other browsers give them.

What a page's scripts can do to others is held in more than one place:

- They reach nothing of NeOS. The engine is inside the Browser, which has no files and no rights but those two (above).
- They read what other sites answer only when that site says so. A request that is more than a page could always send is asked for first
  (`OPTIONS`), and what does not allow it never leaves (`apps/page3.js`).
- The lines of a request that say where it goes, how long it is, whose cookies it carries and which page it comes from are written by the
  Browser and the kernel. The desktop refuses a script's line by any of those names, whatever the Browser lets through
  (`ud_web_line` in `shell/deskcalls.p`), and the kernel writes the length of the body.
- Cookies a site marks `HttpOnly` are not shown to scripts and cannot be written over by them.
- What a site keeps (`localStorage`) is one site's, 1 MiB each, 4 MiB in all; the newest 960 KiB of it, cookies included, stay when the Browser is closed.
- `alert`, `confirm` and `prompt` stand in the page's own part of the window and name the site that asks.

## Sound and films

`<video>` and `<audio>` play in the page (`apps/webav.p`), with the decoders of `media/` ([MEDIA.md](MEDIA.md)): MP4 films (H.264 with
AAC), MP3, Ogg Vorbis, WAV, FLAC and M4A. What is heard goes to the sound service like that of Music and Video (right `sn`); without a
sound card the film runs by the clock.

- **A film comes in pieces.** The player asks for 256 KB at a time (`Range`), where it is or where the reader goes to, and keeps the last
  64 pieces. A film of any length needs no more memory than a short one, and one whose table of contents lies at its end is not fetched
  whole to begin. From a server that knows no ranges the file comes in one answer, as far as an answer may be long.
- **Controls** (`controls`): play and pause, a line to press, the time and a loudspeaker. Over a film they go when the pointer rests.
  A press on the film plays and stops it.
- **Nothing makes a noise by itself.** `autoplay`, and `play()` from a script, work for what is `muted`, and for the rest once the person has
  pressed a key or a button on the page; before that the script gets `NotAllowedError`.
- **Scripts** have `HTMLMediaElement`: `play()` with its promise, `pause()`, `currentTime`, `duration`, `volume`, `muted`, `loop`,
  `canPlayType()`, `readyState`, `error`, the events from `loadstart` to `ended`, and `new Audio()`.
- **One at a time.** What begins to play stops what played before. Leaving the page or closing its tab ends it.
- **The files are strangers' data.** They are read in the Browser's program in ring 3 and nowhere else; damaged ones end with
  "This cannot be played here".

## Tools for people who make pages

Ctrl+Shift+I (or J) opens them at the bottom of the window, Esc closes them (`apps/webdev.p`). *Console* shows what the scripts said and what
stopped them, and has a line for JavaScript that runs in the page, with `await`; the arrow up brings earlier lines back. *Page* is the page as
a tree, as its scripts have made it. *Network* lists the last 64 requests: method, answer, time, size, address. They run inside the page's
engine with the page's rights, so they can do nothing the page cannot.

## What is checked

`tests/test_web.py` runs the engine on its own, on the host: the tree, the styles and the layout of fixed pages against numbers
worked out by hand, the places of the boxes of 93 pages against where Chromium puts them (within a pixel, `tests/weblay`), 286 real HTML files and 360 broken ones without a fault, a page too large, 3000 tables one inside the other, and a
style sheet with more selectors than the engine keeps, and the rules for cookies, case by case. `tests/test_picx.py` holds GIF and WebP pictures against another decoder, dot for dot, `tests/test_svg.py` drawings against Chromium's, and
both feed 400 damaged files each. `tests/test_browser.py` boots NeOS, opens the Browser, fetches pages over
HTTPS from a server whose certificate a test authority signed, follows a redirect, reads a chunked page, goes back, signs in, opens and closes tabs, is a stranger again after the Browser was closed, and is refused by
a server nobody vouches for. `tests/test_js.py` runs scripts and pages with scripts and compares what they write and leave behind
with what Node and Chromium made of the same ones. `tests/test_page.py` runs the Browser's program itself, with the test in the place of the
desktop and the network (`tests/neos_run.py`): clicks, keys, questions, other sites, and pages and scripts far too deep, in a few seconds. `tests/test_browserbar.py` does the same
for what stands around the page: the address and what it offers, bookmarks, menu, panel, first page, settings, sites' pictures. `tests/test_forms.py` fills in one form
on a page without scripts and on one with, and then presses 3000 keys at random. `tests/test_keep.py` holds the connections that stay open against answers of every shape
and damaged ones, `tests/test_gz.py` the unpacking against 147 texts and 20,000 damaged ones. Rule 7's checks for the Browser are in `tests/test_rules.py`.

## What is not there yet

- **Sound and films:** no WebM (VP9, AV1, Opus), no HLS or `MediaSource`, which the large film sites use; no subtitles, no full screen,
  no other speed than 1, one at a time.
- **JavaScript:** no workers, no `WebSocket`, no canvas. `eval` sees the page's names, not those of the
  function it stands in. A tab that is not shown starts its page's scripts anew when it is shown again.
- **Pictures:** of a moving GIF or WebP the first frame is shown. No AVIF. The first 96 of a page are fetched, each at most 2 MiB as a file;
  large ones are averaged down. A picture a page names twice is fetched once. In SVG: no text, patterns, masks, filters or movement.
  Behind boxes: no gradient in a circle that is cut to an ellipse by its corners, no `filter`, no `mask`.
- **Style sheets:** the first sixteen are fetched, those that others name with `@import` with them, one after the other, 1 MiB in
  all, and the page is laid out again as each arrives. A sheet that a script adds later brings no others.
- **Layout:** of `transform` only being moved; no columns of text, no animations (what they end with is shown at once), no web fonts. The 13 fonts
  of the desktop stand in for every family. A shadow inside a box (`inset`) is left out.
- **Writing systems:** Latin letters, with accents taken off, and 16 signs. Other scripts show as a small square.
- **Forms:** no files are sent, there is no calendar for dates and no picker for colours, and a slider is pressed, not dragged.
- **Old servers:** TLS 1.2 only with an RSA certificate and a modern cipher ([NETWORK.md](NETWORK.md)); nothing older. No cache.
- **A scroll bar to drag.** A click on it jumps there; the wheel, Space, Page Up, Page Down, Home and End move the page. A mouse on the
  old PS/2 socket has no wheel here; USB mice and touch pads do. Alt+Left and Alt+Right are in the code but the desktop does not pass them on yet.
- A page with its headers may be 3 MiB at most; a longer one is cut there.
