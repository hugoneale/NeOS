# Engram: what NeOS remembers about its user

The first part of Milestone 3 (roadmap E.2): a memory that VEGA is taught by being told, kept on the machine, that its user can read, correct
and erase. `apps/engram.p`, about 800 lines of P-Type; tests in `tests/test_engram.py`.

## What it does

Say it to VEGA, in its window, a chat panel or the Terminal (`chat vega ...`):

| say | what happens |
|---|---|
| `remember that my name is Hugo` (or `remember ...`, `note that ...`) | kept as a memory, with a number and today's date. The same words twice are one memory. A question (`remember when ...?`) is not kept |
| `memory` (or `what do you know about me?`, `what do you remember?`) | every memory in use, with its number and date |
| `correct 2 to I prefer the light look` | memory 2 says the new words from now on. The line it had stays in the file, marked `old` |
| `history 2` | every version of memory 2 |
| `forget 2`, or `forget the dog` | that memory and its older versions are taken out of the file. By words it only works when exactly one memory has them; otherwise VEGA lists the ones that fit and asks for a number |
| `forget everything`, then `yes` | the file is its heading again. Anything but `yes` leaves it alone |
| `stop using memory` / `use memory` | the memories stay but are not used in answers, until switched back |
| `memory help` | this list, in one line |

When a question goes to the language model, the memories that share words with it are put in front of it, after VEGA's own system line:
*"The user told you these things about themselves, in their own words. Use them when they help:"* and then the lines. When the store is
small the newest of the others go in too, up to 300 bytes, so the model knows a small store whole. Checked with the real model
(Qwen2.5-Coder-1.5B) in the simulator: told "my name is Hugo" and "I prefer the dark look and I write P-Type", the question "What is my
name, and which look do I prefer?" was answered "Your name is Hugo, and you prefer the dark look."

In the booted OS (QEMU started with the kernel file that carries the model, 4 GB of RAM, no hardware virtualisation), with the same
two memories read back from the sealed drive, "which look do I prefer" was answered "I prefer the dark look." after 85 steps in 480
seconds, about 5.6 seconds a step on an emulated processor. The fact is right and the wording is the memory's own: a model this small
often repeats "I" where it should say "you". That is the first answer of the real model in a booted NeOS; it was started by QEMU and not
from the ISO through GRUB; that has been done since ([AI.md](AI.md)).

Without a language model (the standard ISO) the same search answers by itself, and says what it is: *"No language model is in this
build, so this is only what you told me that matches:"*.

## Where it is kept, and who controls it

One text file, `/home/neo/Engram/memory.txt`. It is in the user's home folder, so it is saved to the sealed drive with every other file,
survives a restart, and is unreadable without the drive password.

```
# What VEGA remembers about you. It is kept only on this drive. Delete a line and it is forgotten.
1 told 2026-12-27 | my name is Hugo
2 old 2026-12-27 | I prefer the dark look
2 told 2026-12-28 | I prefer the light look
```

* **The file is the memory.** There is no second copy, no index and nothing learned into the model's weights. Open it in the Editor: a line
  deleted there is forgotten, words changed there are what VEGA is given, a line added there in the same form is a memory. Lines that are not
  memories (the heading, a note written by hand) are left as they are.
* **Every line has its source and its date.** Today the only source is `told`: the user said it, in those words. Nothing is inferred there, and
  nothing is written that the user did not ask for. `noticed` is what NeOS worked out from use: it carries how sure it is and the count it
  was worked out from, and is written only by "remember what you learned" (see Work, below).
* **Nothing leaves the machine.** No code path sends the file or its lines anywhere. The bridge to an online AI
  service (roadmap 5.7, [CIRCUITS.md](CIRCUITS.md)) carries a circuit step's report and cannot read a memory; a test holds that.
* **Limits.** 160 bytes a memory, about 7,600 bytes in all (some 60 to 150 memories). A full file refuses more and says so; it never drops
  an old memory to make room.

## Habits: what NeOS notices, and its guess at what comes next

The first part of roadmap E.3. `apps/habits.p`; it is **off until its user says "notice my habits"** to VEGA.

| say | what happens |
|---|---|
| `notice my habits` (or `start noticing`) | from now on every app that is opened is counted |
| `habits` (or `what have you noticed?`) | the score, the habits it is surest of, and its guess for the next app |
| `stop noticing` | nothing more is counted; what it had stays |
| `forget habits` | the counts and the score are gone. `forget everything` takes them too |

**What is noticed:** which app is opened after which (and which comes first after signing in), and in which quarter of the day.
App names, times of day and counts. No keys, no words, no file names, nothing of what is in a window, and nothing leaves the machine.

**The loop,** each time an app is opened (`hb_seen`, called by `wm_open`):

1. the guess that was made after the last app is checked against this one, and the score is kept;
2. the counts learn this one;
3. a new guess is made: the app opened most often after this one; if nothing ever followed this one, the app opened most at this
   time of day; then the most used app.

Next to its own guess it keeps the simplest guess there is, "the most used app", and scores that too, so `habits` says honestly
whether the loop is any better: *"I guessed your next app right 7 times out of 10. Always guessing your most used app would have been
right 0."* (that is the test's pattern, Calculator and Files in turn). A count that reaches 999 halves its row, so old habits fade.

Everything is in `/home/neo/Engram/habits.txt`, written after every app and read again before the next, so the file is what is known:

```
# What NeOS has noticed: which app you open after which, and at what time of day. Counts, nothing else. Delete a line and it is forgotten.
guesses 10 right 7 mostused 0
after 0 signing in > 7 Calculator : 1
after 7 Calculator > 1 Files : 5
time 1 morning > 1 Files : 5
```

**What it does with the guess: nothing yet, but say it.** `hb_next` gives the guess to whoever wants to show it (the app drawer, the
search field). Nothing is opened, prepared or changed because of a guess, and when that comes it goes through the same allow and deny
as everything an agent does: a guess is never a permission.

**What this is, and is not.** It is counting, and a guess from the counts: a first-order table of "what follows what". It does not
understand why an app was opened, it sees no further back than one app, and it knows nothing of files, sites or what was being worked
on. "Intent" in the sense of the Engram specification (a context map, task traces, a learned predictor that beats baselines on
held-out data, roadmap E.3 and E.4) is what this is the first measured step toward, not what it is.

## Work: the steps of a task, a guess at the next one, and what the work shows

The second part of roadmap E.3. `apps/traces.p`, tests in `tests/test_traces.py` (the simulator) and `tests/test_os_work.py` (the
booted OS). It has its own switch, apart from the habits, because it keeps more: it is **off until its user says "notice my work"**.

| say | what happens |
|---|---|
| `notice my work` (or `learn how I work`) | from now on each app opened, each file opened and each file saved from the Editor is a step |
| `my work` (or `what was I working on?`) | how much is kept, the score of the guesses against two simple guesses, and the guess for the next step |
| `what have you learned?` | what the work shows, each with its count and how sure. Nothing is written by asking |
| `remember what you learned` | those are written into the memory as `noticed` lines |
| `stop noticing my work` | nothing more is kept; what it had stays |
| `forget my work` | the steps and the score are gone. `forget everything` takes them too |

**What is noticed:** an app opened, a file opened in an app, a file saved, in order; and the day and time each task started. A task
is the steps from signing in, or from the first step after 30 minutes without one, to the next such break. App names, file names
and times. No keys, no words, no folder, nothing of what is in a file or a window, and nothing leaves the machine. A file opened by
an app that had to be started for it is one step, and the same save twice is one step.

Everything is in `/home/neo/Engram/work.txt`, read before every step and written after it:

```
# What NeOS has noticed of your work: the apps and files you opened and saved, in order, with the time. Names and times, never what is in a file. Delete a line and it is forgotten.
guesses 12 right 7 habit 5 mostused 3
task 2026-12-29 2102
file 5 Editor | plan.txt
save 5 Editor | plan.txt
open 7 Calculator
```

A line deleted in the Editor is a step forgotten; a line that is not a step stays and is not counted. The file holds about 7,400
bytes (some 200 to 400 steps). Unlike the memory, a full file drops its oldest task to make room: it is a log, and old work fades.

**The loop,** at every step (`tr_step`): the three guesses made after the last step are checked against this one and the score is
kept; the step is written; three new guesses are made from the file as it now is.

| guess | what it is |
|---|---|
| mine (`right`) | the step that most often followed the last two steps; when those two were never seen together, the next line |
| `habit` | the step that most often followed the last step alone, which is what the habits do for apps; else the next line |
| `mostused` | the commonest step |

A guess is checked only by a step it had not seen when it was made, and a guess waiting when a task ends is dropped, not scored.
`my work` says all three numbers and one of three sentences: under 200 guesses it is too few to say; from 200 on it is either better
than both simple guesses, or it "counts as not working" (rule 8). The test writes the three guessers a second time in Python and the
score in the file must be theirs: in its pattern (Calculator, Files, Calculator, Notes, and again) mine is right 15 times of 19
and each simple guess 8.

**What it does with a guess: it says it.** Nothing in NeOS reads a guess to open, prepare or allow anything, and `tests/test_rules.py`
fails when another file starts to (rules 6 and 8).

**What the work shows.** Three things are looked for, and one is said only when it held in more than half of at least 5: the step
most tasks start with, the file opened most, and the quarter of the day most tasks start in. How sure is one more than the times
it held, in two more than the times it was looked at, out of 1000, so 5 of 6 is 750 and nothing is ever 1000. Only `remember what
you learned` writes them, and it writes them as the first `noticed` lines of the memory file:

```
1 noticed 2026-12-23 750 | Noticed, not told: your usual first step is to open a.txt in Editor (5 of 6 tasks)
2 noticed 2026-12-23 750 | Noticed, not told: the file you open most is a.txt (5 of 6 openings)
```

Each line is read back as a claim by `ct_memory` before it is written, and one the contracts do not accept is not written. Kept
again later, a line of the same sort is replaced and keeps its number. They are memories like the others from then on: `memory`
lists them, `forget 2` drops one, `correct 2 to ...` makes it a `told` line, and they go to the language model with a question that
shares their words. The words begin "Noticed, not told" because the sentence the model is given before the memories still says
the user told them; that sentence should name the two sorts apart, and does not yet.

**In the booted OS** the Text Editor is a program outside the kernel. It reports a save to the desktop with one call
(`d_tr_saved`, [PROGRAMS.md](PROGRAMS.md)), which is refused for a file outside what the program was given and takes the app from
the window that asks. Checked in QEMU on a fresh sealed drive, read back with the independent reference: before the switch a file
is edited and saved and no work file exists; after it the steps are there with the day and the time, and the words typed into the
file are nowhere in it.

**What this is, and is not.** It is a log of steps and counting over the last two of them. It has been run only by scripts, in the
simulator and in QEMU: **no real use has been measured**, so nobody knows yet whether the guess beats the simple ones for a person.
That needs some weeks of daily use on a real machine, which NeOS has not started on yet ([REAL-PC.md](REAL-PC.md)). It sees only apps, files opened through Files, the desktop
or the Terminal, and saves from the Editor; not the browser, not what was read or written, not why. It does not learn how its user
reasons. And however long it runs it is a record and a model of what somebody does, not that person.

## What it is not, said plainly

* **It watches very little.** The memory keeps what it is told. The habits, when switched on, count which app follows which and
  when. The work log, when switched on, keeps the names of apps and files opened and saved, in order. None reads the files, the
  screen, the keys or the chats.
* **The search is by whole words.** "What should I cook tonight?" does not find "I am vegetarian", because they share no word. Up to six
  memories go to the model with each question, so a small store is known whole and this matters less than it sounds; a large one needs
  search by meaning (an embedding model), which is roadmap E.3's "measured against plain search".
* **The model's answer is the model's.** A 1.5B model can ignore a memory, mix two up, or state one wrongly. The file is what is true about
  what was told; the answer is not.
* **It is not a model of a person.** It is a list of sentences. Engram as the specification describes it (a personal graph, preferences,
  task traces, prediction, later a decoder for a headset) is Milestone 3 as a whole, and most of it is not started. A consumer EEG headset
  gives a few rough signals, such as attention against rest or a trained yes against no, and not thoughts or words; and a model of
  somebody, however much it is given, is a model and not that person.
* **Not done from E.2:** memories from documents; an audit log of what was read from the
  memory and when (its form exists, see below; nothing keeps one).

## The contracts: every memory is a claim (roadmap E.1)

`apps/contracts.p`, tests in `tests/test_contracts.py`. P-Type has four types for this, checked by the compiler and gone afterwards:
`time` (when), `conf` (how sure, 0 to 1000), `src` (where from) and `epi` (what sort of knowledge: stated, observed, inferred,
predicted, superseded, retracted). A `claim` is a record that starts with all four and can only be written by one statement, `know`,
which the compiler refuses when any of them is missing or is a plain number. So in NeOS code a value about the user without a source
or a confidence does not compile. The test takes each one out of `apps/contracts.p` in turn and checks that the build fails.

**The memory file does not change.** It stays text, in the form above, and stays the memory. `ct_memory` reads the line `eg_line`
has just parsed as a claim:

| line | source | status | confidence | time |
|---|---|---|---|---|
| `1 told 2026-12-27 \| words` | told, reference 1 | stated | 1000 | the date |
| `2 old 2026-12-27 \| words` | told, reference 2 | superseded | 1000 | the date |
| `7 noticed 2026-12-30 620 \| words` | noticed, reference 7 | inferred | 620 | the date |
| `7 noticed 2026-12-30 \| words` | not a claim: a noticed line must say how sure | | | |
| `9 told \| words`, or dated 1970-01-01 (no clock), or a date that is not one | told | stated | 1000 | unknown |

`ct_text` writes a claim back as a line, and for every line in the file's form the result is the same bytes, which is the check that
nothing is lost. Three things to know. "1000" on a told line means NeOS is sure the user said it, not that it is true: the status
`stated` says which. A memory's number is used again after a forget, so number and time together name a memory, not the number
alone. And `eg_line` itself still counts a `noticed` line with no confidence as a memory in use; nothing writes such a line today,
and whatever first writes `noticed` lines must go through `ct_memory`.

The same file holds the forms for what is not built yet, each with one function that writes it: `Node` and `Edge` (the personal
graph), `Intent` (an intent event, with an expiry) and `Audit` (who read or changed which memory, and when). An intent stamped as
the user's own statement, or as coming from the user's own words, stops the program: a prediction is never what the user said
(rule 6). Nothing fills a graph, sends an intent or keeps an audit log yet.

**What the types do not do.** They say that a source and a confidence were given, not that they are right. A claim lives in a
buffer, and plain code can still write bytes into a buffer, so a typed field is checked again when it is read and bytes that
cannot be a claim stop the program. `raw(x)` takes the number out of a typed value on purpose; searching for `raw(` finds every
place where NeOS stops tracking where a value came from. Today that is the test output and the text of the line.

## How it is built

| function | what |
|---|---|
| `eg_file`, `eg_load`, `eg_line` | the file, read whole into a buffer, and one line of it taken apart |
| `eg_add`, `eg_correct`, `eg_forget`, `eg_wipe`, `eg_use` | the five changes. Each rewrites the file in one `afs_put`, which keeps the old contents when there is no room |
| `eg_words`, `eg_has`, `eg_recall` | the question's words (three letters or more, everyday words left out, a last `s` dropped), and the memories ranked by how many they hold |
| `eg_context` | what the model is given: `ai/vega.p` `vega_context` puts it after the system line of one question and then drops it |
| `eg_say` | the sentences in the table above, called by `ch_send` (`apps/chat.p`) before anything else reads the message |
| `eg_answer` | the answer without a model |

The simulator's `X <inode>` command writes a file to stderr, so the tests compare the conversation and the memory file as text.
