# The performance monitor

NeOS measures itself once a second, all the time: where the processor's time goes, who holds memory, what the drives and the network
do, how long a picture of the desktop takes and which window it took that long for. The Task Manager and the System Monitor show it,
and the recorder keeps every reading for up to an hour.

| File | What it does |
|---|---|
| `kernel/prfev.p` | counters added to where a thing happens (interrupts, faults, system calls, drive bytes and waiting), and a queue of processes that began and ended |
| `shell/perfmon.p` | the monitor: a kernel thread that reads the counters once a second, keeps the curves and answers `prf_get` and `prf_do`; the recorder |
| `boot/main.p` | says when a stage of a picture begins (`prf_lap`) |
| `shell/part.p` | counts how much was painted for each window (`rp_work`) |
| `apps/perf.p`, `apps/tmpages.p`, `apps/tmrec.p` | the side that asks and shows (`docs/APPS.md`, "What the Task Manager reads") |
| `apps/perf_none.p`, `tests/perffake.p` | the same two calls where there is no monitor, and with made-up numbers for the simulator |

`tools/build-os.sh` builds the monitor in (`PRF=shell/perfmon.p`). NeBoot alone and the simulators have none.

## Rules

- **Shares are of the whole machine**, in tenths of a percent: one full core of 8 is 125. `-1` is "not measured" and is never shown as 0.
  A core that NeOS has not started counts as part of the machine and has no share of its own.
- **Nothing personal.** Kinds, numbers of apps, and amounts. No window titles, file names, addresses or typed text.
- **In memory only.** A recording is never written to the drive by the monitor. It takes 4 MiB from the memory budget
  (`kernel/budget.p`) while there is one, and is refused when memory is short.
- **It ends by itself** after an hour or 3,600 readings, or when its 4 MiB are full, whoever asked for what.
- **It knows its own cost**: the clocks of its readings while it records, as word 5 of `prf_get 6`.

## The answers

`prf_get(k, a, o)` fills `o` with 64-bit words and returns how many bytes: 0 when there is nothing yet.

| k | What | Words |
|---|---|---|
| 0 | now | 32: version, number of the reading, seconds since the start, cores found, cores in use, MHz, busy share; a second: switches, interrupts, system calls, page faults; KiB: memory in all, taken, kernel, desktop, programs, file cache; drives: bytes read, written, share of the time waited for them, microseconds for an answer; bytes received, sent; pictures a second, their average time in microseconds, and of it drawing, putting together, sending; tenths of a percent of the screen that were painted, late pictures in the last minute, the slowest in microseconds, 1 when a graphics card draws |
| 1 | cores | one word each: its own busy share, -1 when NeOS does not use it |
| 2 | processes | how many, then 16 words each: kind, process number, generation, window, app, share, KiB, wake-ups and system calls a second, bytes of files a second, second it began, milliseconds of processor time, milliseconds its oldest event waits, microseconds of a picture that were spent on it, state |
| 3 | a curve | `a` = which, and range << 8 (0 a minute, 1 ten, 2 an hour): 60 words, oldest first |
| 4 | the last 64 pictures | how many, then drawing, putting together, sending and the window that took most |
| 5 | events after number `a` | how many, how many were lost, then 8 words each: number, second, kind, whose kind and app, a value, two more |
| 6 | the recorder | state, readings, bytes, lost, slow moments, own share, second it began, groups |
| 7 | the record from byte `a` | 32-bit words: 16 of head (`PRF1`), then entries `tag \| words << 8`. Here "not measured" is 0, and the groups in the head say what was recorded |

What kind and app mean: kind 0 is NeOS itself (app 0 the desktop, 1 network, 2 files, 3 sound, 4 USB, 5 kernel, 6 drives, 7 the language
model), 1 a window the desktop draws itself, 2 a program, 3 an agent.

`prf_do(1, groups)` starts a recording, `2` stops it, `3` marks the moment, `4` drops a finished one. -12: no memory for it, -16: one runs,
-11: no reading yet.

## How a number comes about

- **Processor time** is counted in clocks when a thread leaves a processor (`TCYC`, `kernel/sched.p`), and the stretch a thread is in right
  now is added when it is read. Time in an interrupt goes to the thread it came upon.
- **Rest** is the time of a core's idle thread. In a virtual machine that is the time NeOS gave back to the host.
- **A picture's stages**: drawing is the desktop saying what there is (`shell_note`), putting together is painting the tiles that
  changed (`rp_end`, or the graphics card's list), sending is bringing them to the screen. They are times on the clock: what interrupts
  a picture is in them.
- **What a window costs the desktop** is the painting time shared out by the pixels painted for each window, glass and shadows counted
  four times. It is an estimate; the window's own program has a measured share besides.
- **The desktop's memory** is the image and its large buffers; **programs** are their pages and the language model; the kernel has the rest.
- **Slow pictures**: one over 16.7 ms is late. At most once a second the slowest, when it took 50 ms or more, becomes an event.

## Testing

`tests/test_os_perf.py` starts the whole system in QEMU and holds the monitor's numbers against each other and against QEMU's own use of
the processor. `tests/perffake.p` is for the pages that show them.
