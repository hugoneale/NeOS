# Memory and processor limits: the budget

NeOS has no heap for programs to share and no swap. Memory is frames of 4 KiB from one allocator (`kernel/pmm.p`), and whoever
asks gets one until none is left. When the kernel itself then needs a frame for its heap, a page table or a thread's stack, it
stops (stop 3). The budget (`kernel/budget.p`) is the one place that says no before that happens. A language model
(`ai/model.p`) is its first user that gives memory back when asked.

This page is for whoever writes something that holds a lot of memory or a lot of processor time: a model, a full-screen mode,
a guest, a search index, memory regions in a language.

## Where a model lives

**A model is a file on the NeOS drive, never a part of the system slot.** A slot holds 12,288,000 bytes since 0.15.0, about 5.7 MB of it
free, and it is there twice. It is for the system alone. Every model, however small, is a file on the
sealed drive: it is read when it is wanted, takes its memory from the budget below, and is removed like any other file.
Reading one while NeOS runs is not built yet (see "What is not done"): until then a disc made for trying a model carries its weights
in its own image, and no release does.

## What went wrong before

| What | Before | Now |
|---|---|---|
| Programs take memory until 64 frames (256 KiB) are left | the next kernel thread, page table or heap page stops NeOS | a program is refused at the reserve; a model gives its memory up first |
| A model's 64 MiB of caches | taken at start-up; stop 3 when they did not fit | taken when the model is loaded and fits, given back when memory is short |
| A model file with a wrong number in it | the first read past its end stopped NeOS | every number is checked against the file before use; a pass that faults anyway ends alone |
| A prompt longer than the model reads at once | a fault in the desktop's own thread: NeOS stopped | VEGA says the question is too long |
| A pass of the model | ran in the desktop's thread: the desktop stood still for a second per token on a PC, six in a virtual machine | runs in a thread below everything else |
| Work in the idle class | shared the processor half and half with the thread that only halts | the idle thread runs when nothing else can |

## The budget

```
reserve      1/16 of the memory, at least 16 MiB, at most 256 MiB. Only the system goes below it.
classes      BUD_SYS   the kernel's heap, page tables, stacks: never refused while a frame is left
             BUD_PROG  programs in ring 3 (apps, services, modules): held to the reserve, counted by process as before
             BUD_AI    a model's weights and caches: counted, ceiling 3/4 of the memory
             BUD_MODE  a full-screen mode (a guest of the hypervisor today): counted, no ceiling until someone sets one
             BUD_CARD  a graphics card's own memory: a pool of its own, empty until a driver calls bud_card_set
level        bud_level: 0 calm, 1 short (free < 2 x reserve), 2 tight (free < 1.25 x reserve)
```

| Call | What it does |
|---|---|
| `bud_fits cls n` | may the class have `n` frames more: `BUD_OK`, `BUD_OVER` (its ceiling), `BUD_LOW` (the reserve) |
| `bud_take cls n` / `bud_give cls n` | count `n` frames for a class after the same check, and give them back. The frames themselves come from `pmm_alloc` or `late_try` |
| `bud_hold cls n` | count frames the class has already (memory that came with the image): only the ceiling is checked |
| `bud_may cls n` | the check alone, for a class that is not counted (programs), with the refusal noted |
| `bud_room cls` | how many frames the class could still be given now |
| `bud_limit cls n` | set a class's ceiling in frames (0: none) |
| `bud_level`, `bud_asked`, `bud_asked_clear` | how short memory is, and the largest request that was refused |
| `bud_reclaim need` | called by the kernel when it has to refuse: whoever can do without memory gives it up. `shell/reclaim.p` in the full image (the model in `ai/model.p`), nothing in the kernel alone (`kernel/bud_none.p`) |
| `bud_card_set n` | a driver names its card's memory; `BUD_CARD` then takes and gives like any class, from that pool and not from RAM |

Everything is frames (4 KiB) and plain numbers in one static. The calls that change a count belong under the kernel lock
(`irq_save`), as the frame allocator's do.

### An app that does not fit

`uw_start` (`shell/usrwin.p`) asks for all of a program's pages before it takes one. If they are not there, `bud_make_room`
(`shell/reclaim.p`) has whoever can do without memory give it up, the model's caches first and then its weights, and asks again.
If that is not enough the window says "Not enough memory to open this app. Close another app, then open this one again.", and
"Open again" tries once more. Nothing was started, so there is no report.

### Rules for a new user of memory

1. **Ask before taking.** `bud_take` first, the frames second, `bud_give` when they go back. A no is an answer the user sees in
   words, never a stop.
2. **Say what you can do without.** If part of what you hold can be rebuilt (a cache, an index, a picture that can be drawn
   again), look at `bud_level` when you are idle and give it back at 1. If you can be asked to give it back at once, that goes
   into `bud_reclaim`.
3. **Large pieces are taken late.** A buffer of 1 MiB or more that is not needed by everyone goes into `kernel/LATE` as
   `NAME when asked`: the build takes it out of the image, `late_try` takes it (and may say no), `late_give` returns it.
4. **Never free what another thread may be reading.** The model's weights are read by the desktop's thread too, so they are
   freed only from that thread's own tick.

On a PC with 512 MB the system and its buffers leave about 133 MB free (0.15.0: 109; since then the unpacked programs go back after the
start and Backup's map is taken with the first backup drive), and a model's two caches are 64 MB of that. What is
left is less than twice the reserve, so the caches go back after every answer and are taken again for the next. From 1 GB on they stay.

### For the threads that share this

- **Smart search in Start** (a small model that is always ready): it is `BUD_AI` like any model. Keep its weights small enough
  that `bud_hold` passes on a 512 MB PC (AI's ceiling there is 384 MB, and the image's own 186 MiB counts against the machine,
  not against the ceiling), take its working memory with `bud_take`, and give that back at level 1. It should not use
  `MODEL`'s slot: that one is VEGA's and is set aside when memory is tight.
- **The mode switcher**: a full-screen mode is `BUD_MODE`. Set its ceiling with `bud_limit BUD_MODE n` when a mode starts and
  count what it takes. Entering a mode may call `bud_reclaim` first: a game outranks an idle model.
- **Prism's memory regions**: a region is a `bud_take` of its size in a class and a `bud_give` at its end. The class is the
  owner's, so a region inside a model is `BUD_AI`.
- **A graphics card** (the RTX 5060 Ti has 16 GB of its own): `BUD_CARD` is there so that a model on a card is checked the
  same way, against the card's memory. NeOS has no driver for that card yet, so the pool is empty and every request is refused.
- **Tensors (`lib/tn.p`)**: one buffer per job, taken through `bud_take BUD_AI`, run in a guarded thread.

## Processor time

| Thing | Where |
|---|---|
| Four classes, 0 real time to 3 idle; a class runs only when no class above it can | `kernel/sched.p` |
| The idle thread is outside the round of class 3 | `sched_find`, `sched_pick` |
| A guarded thread (`T_GUARD`): only computes on memory of its own. A fault in it ends the thread and is kept in `GFAULT`; `thread_end` ends it from outside | `thread_guard_fault`, `thread_end` |
| The desktop's loop gives a waiting pass one tick (10 ms) in a round that had nothing to do, and in every eighth busy round | `mdl_idle`, `boot/main.p` |

The full image runs on one processor today (`smp_init` is called only by the kernel's own tests). On one processor "slows down
while you use the PC" is exact: a pass has the time the desktop does not use, and at least one tick in eight rounds when the
desktop is busy all the time. When the full image starts the other processors, a pass moves to one the desktop is not on, and
`thread_end` already waits for a processor that is still inside the thread.

A guarded thread is not a sandbox. It runs in ring 0 and could write anywhere; the guard catches the faults of code that is
bounds-checked by the compiler, which all P-Type is. A model from a stranger belongs in a program of its own in ring 3, with
its weights lent to it (`kernel/lend.p`). That is the next step, and it is not done.

## What a model does (`ai/model.p`)

```
none ──(no model in this build)
bad ───(a number in the file is wrong: its memory goes back)
nofit ─(weights above AI's ceiling, or no room for the caches above the reserve: its memory goes back)
ready ──level 1 and idle──▶ resting ──a question──▶ ready
  │                           │
  │ someone refused memory    │ someone refused memory again, or level 2
  ▼ (answer cut, says why)    ▼
resting                     set aside (weights freed; back at the next start, they come with the image)
ready ──a fault in a pass, or a pass of five minutes──▶ stopped (all memory back; back at the next start)
```

VEGA says which of these it is in words (`tools/genvega.py`, messages 26 to 32), the agents fall back to their fixed steps, and
the log has one line for each change (`mdl rdy`, `rst`, `wak`, `asd`, `nof`, `bad`, `stp`, `cut`).

## What is not done

- **A model cannot be loaded again without a restart.** The weights travel inside the image, so once freed they are gone until
  the boot loader reads them again. Loading a model from a file on the drive is the step that makes "unload" something that
  costs nothing; it needs files of a gigabyte on that drive.
- **A real program running the machine out of memory is tested only in the kernel's own tests.** `tests/test_os_model.py` sets
  the reclaim off with a switch, at the place where `proc_page` would.
- **The real model was not run here.** The tests use P-Type's 81 KB random model: same file format, same code, no meaning.
  The fit check for a 996 MB model on a small PC is arithmetic until someone starts that image.
- **A program that asks for more while it runs** (`sys_room`, the Browser's scripts) and is refused still ends, and its window
  then says that it stopped because of an error.
- **Programs are held to the reserve, not counted as a class.** Their pages are counted per process (`P_PAGES`), and the
  ceiling of 240 MiB a process is unchanged.
- **The Reflex Engine still controls nothing.** The budget's level is a rule, not a prediction (rule 8).
- **Sharing a model's work between NeOS computers through the Hive** is planned and not in this change.

## Tests

- `tests/test_kernel.py`: "the budget keeps a reserve for the system, holds a class to its ceiling and counts what is given back".
- `tests/test_os_model.py`: four starts of the whole system with the small model: it loads and answers while the desktop
  draws; a read past its end stops the model alone; a model above AI's share is not loaded; memory asked back cuts an answer,
  the next question wakes the model, and asked back again the weights go.
