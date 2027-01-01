# Calls in the Browser: the way to Discord

**A plan. None of it is built.** On 1 January 2027 Hugo chose that Discord runs as its own website in NeOS's own Browser, not in another
system's browser beside NeOS. The renders show what NeOS puts around it.

## What holds throughout

- **The website, unchanged.** No client of our own on Discord's private interface, no reading or altering its page, no user tokens. Discord's
  [terms](https://discord.com/terms) forbid reverse engineering and let it close accounts.
- **Nothing that looks like Discord's.** Its [brand rules](https://discord.com/branding) forbid copying its look and distorting its logo. The app has a picture of
  our own and says that Discord neither made nor endorses it.
- **The Browser says what it is.** It does not pass itself off as Chrome or Firefox to get in.
- **General web features only.** Every step is a standard that other sites use too. Nothing is written for one site.

## What the site asks for, and what the Browser has

Discord names [Chrome 108, Edge 86, Firefox 142, Safari 15.4 and Opera 72](https://support.discord.com/hc/articles/213491697) as its oldest browsers. Since March 2026 a call
needs its [end-to-end encryption](https://discord.com/blog/bringing-dave-to-all-discord-platforms), which in a browser uses encoded transforms, workers and WebAssembly.
"Needed" below is taken from those pages where they say so, and is otherwise a guess until step C0 has measured it.

| Part | Today |
|---|---|
| Language, tree, events, `fetch`, large libraries | there ([BROWSER.md](BROWSER.md)); scripts have 48 MiB, a page 3 MiB, both probably too little |
| `WebSocket`, workers, canvas, file upload, web fonts, CSS animations | missing |
| WebAssembly | missing. Encrypting every packet needs it fast, so it has to become machine code; how a program may run code it made itself is a question for [SECURITY.md](SECURITY.md) first |
| WebRTC: finding a way through the router, its key exchange and encryption, packets by UDP | missing for pages |
| Sound: the microphone | there for a program with the right `mi`; the Browser does not have it, and no page can ask |
| Sound: Opus both ways, taking the echo out, evening out late packets | missing |
| Pictures: reading H.264 | there, for films |
| Pictures: writing video fast enough, VP8 or others where the other side wants them | missing; there is no video encoder in NeOS |
| Pictures: the screen or one window as a source | missing |

## The steps

Each ends with something that can be seen, and is useful without the ones after it.

| # | Step | Done when |
|---|---|---|
| C0 | Measure: open the sign-in page in the Browser as it is and list which features it asks for and misses | the table above holds measured facts |
| C1 | The modern page: `WebSocket`, workers, canvas, more memory, fonts, and what C0 found | the sign-in page looks right and answers, and our own test pages match Chromium |
| **Gate** | **Hugo signs in himself.** Discord may refuse a browser it does not know, or its check for humans may | signed in, or this stops here and Hugo decides again |
| C2 | Text: reading and writing messages, pictures, unread count, messages behind the bell, the dock and the tiles | a message sent from NeOS arrives, and one sent to it shows in the bell |
| C3 | WebAssembly as machine code, after its security rules are agreed | its public test suite passes, and damaged modules harm nothing |
| C4 | Voice: WebRTC, Opus, the microphone with a question for each site, echo | a voice call between NeOS and Chromium on our own test page |
| C5 | The encryption of calls: encoded transforms in workers | Hugo talks in a Discord voice channel |
| C6 | The screen: NeOS's own sheet to choose what is shown, a video encoder, hiding messages and private windows | friends see NeOS moving in the call |
| C7 | In the ISO as an app of its own, with the call in the top bar and its tiles | the renders, for real |

## Where it can fail

1. **The gate.** Signing in depends on Discord, not on us. That is why it comes before the large steps C3 to C6.
2. **Speed.** A call with a shared screen has to encode video on the processor while the desktop draws on it. Nobody has measured that here.
3. **Discord changes.** The site can start to need something new on any day. Each time the Browser has to follow.
4. **Security.** Machine code made from a page, a microphone and open UDP are the three largest openings the Browser would ever get. Each gets its
   own question to Hugo, its own right and its own tests.
