# Reports: one format for everything that goes wrong

When a program dies, a service ends or the kernel itself stops, NeOS writes down what happened as a small text file in
`/home/neo/Reports`. The files all look the same, whatever went wrong, so a person and an agent can read any of them the same way.
Roadmap step 3.5. `tests/test_reports.py` makes a service and the kernel fail on purpose, restarts, and reads both reports;
`tests/test_programs.py` does the same for a program.

## The format

```
NeOS report, format 1
service: net
what happened: it used memory that is not its own
clock: 18:08
seconds since start: 96
started again, times so far: 1
exception: 14 0x15
at: 0x1000
address: 0x1000
last system call: 2
stack: 0x803fffff20
r15=0x88 r14=0x100 r13=0x8000109a20
...
```

* Line 1 is always `NeOS report, format 1`.
* Line 2 says what the report is about: `program: <name>`, `service: <name>`, `kernel: <version>` or `agent: <name>`.
* `what happened:` is one sentence in plain words. `clock:` and `seconds since start:` say when.
* After that come the lines that are known for this kind, each as `key: value`. A reader skips keys it does not know.

| About | Extra lines | Written by |
|---|---|---|
| a program | exception, at, `function:` and `line:` (the next section), address, last system call, stack, the registers | `uw_report` in `shell/usrwin.p`, when its window is told that it died |
| a service | started again (times so far), and the program's lines when it died of a fault. Without a fault it says "it was ended from outside", "it stopped answering and was ended" or "it ended by itself" | `rpt_service` in `shell/report.p`; `kernel/svc.p` keeps the processor's state because the process's number is used again at once |
| the kernel | exception, at, address, or the reason number; `called from:` with the return addresses up the stack; `function:` and `line:`, `called from, by name:` and `called from, by line:` | `rpt_kernel`, at the next start |
| an agent | nothing more yet | `rpt_agent name why`. Quack files one when it has read what stopped the last run |

File names are `<name>-<n>.txt` (`calc-1.txt`, `net-1.txt`, `kernel-1.txt`), the last eight for each name. A copy of each report's
text goes to the serial line.

## The line it happened on

```
NeOS report, format 1
program: terminal
what happened: it ran an instruction that does not exist
exception: 6 0x0
at: 0x800001d605
function: nsh_exec
line: prog/terminal.p:9
```

Every check P-Type puts into a program (a place outside a buffer, a division by zero) has an end of its own, and P-Type notes for each
of them, and for every other place in the code, the line it comes from (`map N lines`). `tools/mklines.py` takes that line back to the
file it was written in, through the joining, lowering and leaving out the build does, and packs one table for the kernel, each service
and each program: about 1.2 million places in 0.9 MB. They lie in the system file behind the packed programs, so an installed or
updated NeOS always has those of its own build; the code is the same bytes as without them. `shell/lines.p` unpacks one table when there
is a report to write, and gives the memory back.

* `it ran an instruction that does not exist` at such a place means that a check of the program stopped it on that line.
* P-Type compiles a short function in place where it is called. `function:` is then the one around it, `line:` the line in the short
  one: above, `nsh_exec` called `term_past`, and line 9 is in `term_past`.
* A line in a file under `build/` is one that a script of the build wrote.
* There is no line for an address outside the program (a jump to nowhere), for a driver from a package of its own (`kernel/mod.p`), and
  for a system built with a P-Type that does not know `map N lines`.
* The record of a stopped kernel says which build it was. When the system was updated in between, the report gives addresses alone and
  says so, because the new tables would name the wrong lines.

`crash line` in the Terminal makes the Terminal read past the end of a buffer, to see all this.

## A kernel that stops

A panic bundle goes to the screen and the serial line and is gone after a restart, and a kernel that has just stopped cannot trust
its file system. So `kstop_note` (`kernel/trace.p`) puts a small record into **one sector of the NeOS drive outside the file
system** (sector 8, between the NeSecure header and the asset pack): the exception or the reason, where it happened, the address
it touched, the time, and up to 16 return addresses. At the next start, once the desktop is up, `rpt_tick` finds the record,
writes `kernel-<n>.txt` from it and clears the sector: one stop, one report.

**The registers are not kept.** They can hold whatever the kernel was working on, a key included, and that sector is not part of
the sealed drive. Addresses of code are not secret. The full bundle with registers is still on the screen and the serial line.

On a drive the disk service holds ([SERVICES.md](SERVICES.md)) the stopped kernel cannot ask the service, so it resets the
controller and writes the sector with drivers it keeps for this alone (`blk_emergency`, `kernel/blkcli.p`).

Nothing is kept when the drive has not been found yet (a stop very early in the start), in Bedrock (where every write is
refused), or from the disc without a drive (the RAM drive is gone with the power).

`stoptest` on the kernel's command line makes the kernel stop itself one minute after the desktop came up, by a real page fault.
It is there for the test only.

## Not yet

* Of the agents only Quack files a report, and only about a stop of the kernel.
* A program's report names the place it stopped at, not who called it: its stack is not kept.
* A stop on the real PC has not been tried: it needs a drive the stopped kernel can still write to with interrupts off.
