# Keyboard layouts

What is printed on the keys: US, UK, German, French, Spanish, Italian, Portuguese, Swedish, Norwegian and Danish. Settings, Language and
region, Typing chooses one (`S_KBD`, kept with the other settings). NeOS starts out as US, because nothing in a PC says what is printed
on its keyboard.

| File | What |
|---|---|
| `boot/keys.py` | the layouts as text: four rows of keys, each alone, with Shift and with AltGr. `boot/gentexts.py` makes the tables of them. **A new layout is a new entry here** and a name in `apps/settings.map` |
| `boot/hw.p` (`kbd_poll`) | which key was pressed, as an American keyboard has it, and a note of the key itself in `KLS` |
| `shell/fkeys.p` (`kl_key`) | the letter that key has in the layout in use |

- **Letters beyond ASCII** reach an app as `LN_CHAR` and the Unicode number, as those of the emoji keyboard do (`apps/line.p`).
- **Accents** (`^` and `´` on a German keyboard) wait for the next letter: `´` and `e` give `é`; `´` and the space bar give the accent alone.
- **AltGr** is the right Alt key. With the US layout that key stays Alt.
- **Shortcuts** go by the letter on the key: Ctrl+A is the key with an A on it. Ctrl and a digit works without Shift on a French keyboard too.

## Passwords

The screen that unlocks the drive comes before any setting can be read, so it takes every keyboard for an American one. NeOS's own
passwords (the drive's and the account's) are therefore kept as the *keys* they are typed with, by their American letters: `kl_canon` turns
what was typed in the desktop into them before it is hashed or handed to NeSecure. Pressing the same keys opens the same lock with any
layout, and a password from before there were layouts goes on working. Other secrets, such as a key for an online service, are the
letters themselves.

For that to hold there is one way only to type each sign, which `boot/keys.py` checks. So a layout that in other systems has `€` on two
keys has it on E alone here, `^` on a French keyboard is the accent key and the space bar, and an accent does not make a letter that has a key of
its own (`¨` and `a` on a Swedish one).

## What is checked

`tests/test_keys.py` (simulator): every key of every layout, accents, shortcuts, passwords. `tests/test_os_keys.py` (QEMU): a UK keyboard
from the key itself to the letter on the screen, and the account's password after the layout was changed.

Not done: Caps Lock (no layout has it yet), switching between two layouts with a shortcut, the NeBoot terminal and the recovery key in
any layout but US, and programs for Windows in the sealed box.
