# The screen for a program that shows or records it

There is one way for a program to see the screen: a call, a lesson, a recording. The program asks, and NeOS asks the person.

## What the person sees

1. **The question.** "… wants to show your screen to others" or "… wants to record your screen", over the darkened desktop. The whole
   screen or one window is chosen, and then **Share with privacy mode** (Enter), **Share everything** or **Cancel** (Esc). Privacy mode
   ([PRIVACY.md](PRIVACY.md)) is the one that is offered first. The sheet is NeOS's own; the program cannot draw it, change its words or press its buttons,
   and for the first 400 ms it takes no answer, so a key meant for something else is none.
2. **While it is seen** a red line lies round the screen or the window, and a small bar says who looks, with **Stop**. **Super+Esc** stops
   it from anywhere.
3. **Privacy mode does not go off by accident.** Switching it off while others look asks once more. It stays on when the sharing is over.

A program can only ask while its own window is in front, and after a no not again for three seconds.

## What the program gets

Pictures, one each time it asks for the next: at most 1280 x 720, 4 bytes a pixel, 0xRRGGBB. With privacy mode the covers are drawn before the words
(that is how it works), and the first picture is made two frames after the answer, so no picture without covers exists anywhere.

- **One window** is painted by itself, so nothing that lies over it or beside it is in the picture, not even a message. A window that is hidden
  or closed gives no new picture; when it is closed, the sharing ends.
- **The sign-in and lock screens** are never in a picture: it stands still until the desktop is back.
- **With a graphics card** NeOS paints with the processor while the whole screen is seen, because what the card paints cannot be read back. It goes back
  to the card by itself. One window needs no such change.
- When it ends the last picture is wiped.

## For a program

The right `se` in its line of `prog/PROGS` or `app.txt`, and the following in `prog/sdk.p`:

```
see_ask(win, kind)     kind 0 to show, 1 to record: 1 when the person is being asked, 0 when it may not ask now
see_state()            state | width << 8 | height << 24 | number of the picture << 40
                       state: 1 asked, 2 seen, 3 the person said no, 4 the person stopped it, 5 the program did or a window is gone
see_next()             makes the next picture. Its number grows by one when it is there, and it then stands still until the next call
see_rows(o, off)       bytes of the picture from byte off on, as many as o holds: multiples of 8, at most 65536 a call. 0: not allowed
see_stop()
```

`tests/share/eye/eye.p` is a whole program that does it in sixty lines. The pixels go through system call 56 (`see_copy` in `kernel/game.p`): the
kernel copies them into the program's own memory, for the one process the desktop named (`see_bind`), and refuses every other.

What is not there: sound of the computer, the pointer as a thing of its own (it is part of the picture), and an encoder for films. A program that
records or sends has to pack the pictures itself.

Code: `apps/share.p`, `ud_share_*` in `shell/deskcalls.p`. Tests: `tests/test_privacy.py --only sharing` in the simulator, `tests/test_share_os.py` booted.
