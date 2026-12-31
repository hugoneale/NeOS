# The search in Start

One line, three speeds, all on this computer. `shell/find.p` keeps the list and draws it, `shell/smart.p` reads the line.

| | What it finds | How |
|---|---|---|
| At once | Apps, settings, switches, files by name, people by name, company, email or any part of a number, words inside files | Names as they stand. People come from `Documents/Contacts.vcf`, read again when that file changes. A number is found with or without the country code |
| By what it is for | "make the letters bigger" finds Text and size | A table made ahead of time from word vectors (`apps/smart.tab`). No model runs |
| Something to do | "i want a timer for 5 minutes" | Fixed rules in `shell/smart.p`: which words stand in the line, and what times, days and numbers it names |

The whole name of a file with its ending ("setup.exe") puts that file first, before every app the words only touch.

It reads the line again at every key, which takes about 0.13 ms in the Linux build. **Nothing happens until Enter or a click.**

## What it does

| Say | It does | Ctrl+Z |
|---|---|---|
| "timer for 5 minutes", "wake me up in 20 minutes", "stop the timer" | writes the timer the Clock runs, or takes it out | yes |
| "wake me up at 7", "alarm for half past six every day", "alarm at 7 on weekdays" | adds an alarm | yes |
| "remind me to call mum tomorrow at 5pm", "... every monday", "remember to buy milk" | adds a reminder | yes |
| "dentist on tuesday at 2:30", "anna's birthday 5th march" | adds it to the Calendar | yes |
| "turn on dark mode", "night light off", "mute", "less animation" | turns the switch | yes |
| "volume 40", "louder", "brightness 80%" | sets it | yes |
| "lock", "sleep", "restart", "shut down" | what the power menu does, unsaved work is asked about first | no |
| "what is 15% of 80", "12*7" | shows the answer, Enter copies it | no |
| "check my computer for problems", "fix my printer driver" | hands the line to the agents as a job. They ask before they change anything | in the Hive |
| a question, "write a poem about the sea" | asks VEGA in the Hive | |

The row says what will happen before it does ("Rings at 14:07"). Ctrl+Z takes the last one back while its row stands there, unless the file has
been changed by something else since. Enter twice does a thing once.

## Rules it keeps (docs/RULES.md)

- **6.** Meaning only orders rows to open. What can be *done* comes from the fixed rules alone.
- **7.** Nothing that is typed leaves this computer. The web row stands last and says so.
- **8.** Search by meaning is held against counting shared words. The descriptions people might type were written for the test, 60 to choose the
  numbers with and 101 that nothing was tuned on. In the list as it stands on the screen:

| 101 lines not tuned on | right first | among the first three |
|---|---|---|
| By meaning | 83 | 93 |
| Counting words | 81 | 91 |

The lead is small, and both the lines and the descriptions come from the same writer. Real use may differ.

## Changing it

- What an app or a page is for: a line in `apps/smart.txt`. Then `python3 tools/gensmart.py VECTORS`, where VECTORS is the JSON file of the
  npm package `wink-embeddings-sg-100d` 1.1.0. The new `apps/smart.tab` goes in with the change. Builds need only the table.
- A word the rules should know: `CLASS` in `tools/gensmart.py`. The builds read it from there.
- A new thing to do: a function `iq_a_...` in `shell/smart.p`, what it says in `iq_say`, what it does in `iq_do`.

## Limits

- The words are English.
- Files are found by name and by the words in them, not by meaning.
- One thing to do in a line.

## Credit

The table is made from **wink-embeddings-sg-100d** 1.1.0, MIT licence, copyright (c) 2024 GRAYPE Systems Private Limited, itself made from
GloVe (Pennington, Socher, Manning 2014).
