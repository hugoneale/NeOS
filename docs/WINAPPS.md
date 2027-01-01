# Windows programs in NeOS

Hugo's wish: install an `.exe`, and NeOS takes it apart and rebuilds it in P-Type so that it is safe and faster. This page says what
of that can be built, in which order, and what exists today. It is stage 9 of [ROADMAP.md](ROADMAP.md) and section 2.8 of the design
document (the install pipeline: quarantine, scan, report, permissions, blocked call-home).

## What is true about the wish

* **Safe** can be had in full, and without rebuilding anything: a program is safe when it runs in a process that was given nothing.
  NeOS already starts programs that way ([PROGRAMS.md](PROGRAMS.md)). A Windows program in such a process can read no file, open no
  connection and see no other program unless Hugo allowed it, whatever its code tries.
* **Rebuilt in P-Type, automatically, for any program** cannot be promised by anyone. A compiled program no longer says where its
  code ends and its data begins, which numbers are addresses, or what a jump through a table can reach. Tools that lift machine code
  work on much of a program and fail on the rest. What can be built is a translator that proves, function by function, that its P-Type
  does the same as the original, keeps the original code in the sealed box for whatever it could not prove, and reports the share.
* **Faster** is not to be expected from translation. A Windows program is already machine code for the same processor. A rebuilt
  function can become safer (bounds checked, no stray jumps). Whether it is faster is measured each time and reported (rule 8).

So the order is: **read it, box it, run it, then rebuild what can be proved.**

## The stages

| # | Stage | Check | State |
|---|---|---|---|
| W.1 | **Read.** Take a file apart without running it: what it is, which processor, which Windows functions it asks for, what is unusual about it | `tests/test_pe.py` | **done** (`apps/pe.p`) |
| W.2 | **Quarantine and report.** A program that arrives is kept where nothing can start it. A window says in plain words what it is and what it could ask for, with the function that shows each point. Starting it is greyed out, with the reason, when the box cannot run it | every control pressed in `tests/test_controls.py`; the window's answers and the move in `tests/test_apps.py`; it starts as its own program in `tests/test_programs.py` | **done** (`apps/check.p`, `prog/check.p`). Nothing starts from Quarantine |
| W.3 | **Permissions.** Each thing the report found becomes a switch: a folder, the network, sound, the clipboard. Everything is off until switched on, and the choice is saved with the program's hash, so a changed file asks again | a program started with the network off cannot connect; the refused attempt is shown ("blocked call-home") | **files done** (`apps/perm.p`): a folder of its own, off until switched on, for exactly that file. **Call-home blocked and shown** (`box/win_net.p`). A switch that lets a program out follows |
| W.4 | **The box, first form.** A ring 3 process with no rights that loads a 64-bit Windows console program, and answers its Windows calls from a small set written in P-Type. The kernel's part: memory a process may run code from, a per-thread GS base, and a way for the box's own code to hand the processor to the program and get it back on every Windows call or fault | a real `hello.exe` built by a Windows compiler prints its line; a wild pointer in it ends the box and nothing else | **done** (`kernel/box.p`, `box/win.p`, `prog/box.p`, `tests/win`): real programs run in the kernel's self tests, and from Program Check in the booted system (`tests/test_box.py`) |
| W.5 | **More of Windows.** Files (inside the folder it was given), time, memory, threads, then windows and drawing mapped to NeOS windows; the processor's floating point state saved for each process; 32-bit programs | a list of real programs, the share that start and the share that work, published with every release | long |
| W.6 | **Whole Windows.** For programs the box cannot run: Hugo's own licensed Windows as a guest of the Twin Core ([TWIN.md](TWIN.md), another thread's work), behind the same report and switches | a program that refuses the box runs in the guest, and its call-home is blocked the same way | needs the Twin Core |
| W.7 | **Rebuild.** Lift chosen functions of a boxed program to P-Type, prove each equal to the original on recorded runs and by checking, and swap it in. What could not be proved stays original and boxed | the share of a program's run time spent in rebuilt code, and its speed beside the original | research; may end as "helps for these kinds of code only" |

## W.1: what the reader tells

`pe_scan` in `apps/pe.p` reads the file's bytes and fills a table of numbers. Nothing in the file is run. Every read is checked against
the file's length and every loop has a fixed bound, because this is the code that meets a hostile file first.

* **What it is:** a Windows program, library or driver; for x86, x64 or ARM64; with windows or for the console; a .NET program; an
  installer (NSIS, Inno Setup, or one that carries an archive). Also told apart, so that the report can say so: MS-DOS and 16-bit
  Windows programs, `.msi` packages, Linux and macOS programs, archives and scripts.
* **What it says about itself:** company, product, description and version. Nothing proves these, and the report must say so.
* **What it can ask Windows for,** from its list of imports (`apps/pe_api.txt`, 14 kinds): files, the network, Windows' settings
  store, starting other programs, reaching into other programs, watching the keyboard, services and drivers, encryption, fetching
  more code while running, windows, sound, the clipboard, games graphics, camera and microphone. For each one the first function that
  showed it is kept, so the report can name it.
* **What is unusual:** code that can be rewritten while it runs, a start outside the code, packed or encrypted code (measured: more
  than 7.2 bits of randomness a byte), hardly any imports, built without Windows' two usual protections, code that runs before the
  start, a request to run as administrator, headers that do not fit the file.
* **A signature** is seen, not checked. Checking it (the chain up to Microsoft's roots) is a later step; until then the report says
  "carries a signature NeOS has not checked".

**What this cannot know.** The list of imports is what the program admits to. A program can fetch any other function while it runs,
and a packed one shows almost nothing. So the report says "at least", and the report is never what keeps NeOS safe: the box is.
This is not a virus scanner, and it does not claim a program is harmless.

**Tested** (`tests/test_pe.py`): programs written byte by byte for every point above, in 32 and 64 bits; the real Windows programs
the build machine has, where the `pefile` library must read the same libraries, functions and version texts; 3,000 damaged files
with no fault; and a file made to keep the reader busy, which is answered in well under a second.

## W.2: Program Check and Quarantine

Opening a program in Files or from the app drawer no longer hands it to the Editor. A file that begins like a program (Windows, MS-DOS,
Linux, macOS, a Windows installer package) opens in **Program Check**: what it calls itself and who it says it is from ("Nothing proves
this"), one row for each thing it can ask for with the function that showed it, a second tab with what is unusual, and two buttons.
**Run in a sealed box** opens the Sealed Box (W.4). It is greyed out and says why for a file in Quarantine and for what the box cannot
run: a program with windows of its own, a 32-bit or ARM one, a .NET one, a driver or a library. **Move to Quarantine** moves the file to `/home/neo/Quarantine`.

In the NeOS image the reading happens only in Program Check's own process (`prog/check.p`: it may read and move the user's files,
nothing else). The desktop shares the kernel's memory, so its copy of the window (`apps/check_os.p`) holds no reader at all and only
says that the drive is needed. The simulator keeps the reader inside, for the tests.

Limits today: a file must fit in the 16 MiB the program has for it, and in the memory `/home` is kept in; nothing arrives from the
network yet, so nothing is put into Quarantine by itself.

## W.4: the box, first form

A box is an ordinary NeOS process with one more right (`UR_BOX`, 16384; no program of NeOS has it yet). Two parts:

**The kernel's part** (`kernel/box.p`) knows nothing about Windows. `xmap(pages)` (call 40) gives the process memory it may write
and run. `enter(ctx)` (call 41) hands the processor to the guest with the registers in `ctx`, for as many ticks of the clock as the host says. The guest's next `int 0x80`, whatever
its number, any fault of the guest, and the end of its ticks end its turn: its registers go back to `ctx`, and the host returns from `enter` knowing
which of the three it was. So **a guest cannot make a system call at all**: what it can do is what its host does for it, and the host
can do what the process was given, which for a box is nothing but writing text. A guest that overwrites its host has gained
nothing; the host had no more rights than the process the guest already is in.

**The Windows part** (`box/win.p`, compact P-Type) is the host. It checks the file (64-bit, for this processor, every number
inside the file), lays the program out as Windows would, with its stack below it and nothing below that, moves it to where it
stands (relocations), and gives every function the program names a stub of eight bytes: `mov eax, n / int 0x80 / ret`. A call
into Windows ends there and arrives in P-Type as question n, with the arguments in the registers Windows uses. Answered so far:

| function | answer |
|---|---|
| `ExitProcess` | the program ends with that status (so does a return from its first function) |
| `GetStdHandle` | a number for input, output or errors |
| `WriteFile` | text on output or errors, after the address and length were checked to lie inside the box |
| `lstrlenA` | counted, inside the box only |

Everything else gets a stub too, because programs name far more functions than they call. If the program does call one, the box
does **not** guess an answer: it closes the program and knows the name of the function (`0xC0000139`, as Windows says it). A
fault closes the program with the kind of fault and its address (`0xC0000005` for memory, as on Windows).

Measured by `user/wintest` in every kernel start (`kernel/ktestbox.p`), with the programs of `tests/win` (C sources beside
them, built by `tests/win/build.sh` with mingw-w64, no C library):

* `hello.exe` is moved, asks five things, writes `Hello from a Windows program. fib(20) = 6765` and leaves with status 7;
* `wild.exe` writes through address 8: the box reports a page fault at 8, and the host and NeOS carry on;
* `lost.exe` calls `Beep`: closed, and the name is known;
* `spin.exe` never ends and never asks: the processor comes back every five ticks, and after twenty the program is closed;
* a file cut off in the middle, one that is not a Windows program and one whose numbers point outside itself are not started;
* a process without the right gets no box.

What this form does not have, and so what no one should conclude from it: the guest's pages are all writable and runnable; nothing is faster than on Windows, and nothing has been rebuilt.

### Started from Program Check

Run opens a **Sealed Box** window: a process of its own for each run (`prog/box.p`). It shows what the program writes, how it ended in
plain words (by itself with its status, a fault, a missing function and its name, stopped by you) and a **Stop** button. While
the program computes, the host gets the processor back every few ticks and looks for a click, so Stop works on a program that never
asks for anything; closing the window ends both. Opened without a file, the window offers a small sample program (`tests/win/hello.exe`).

What the program's host can reach, and so the most a program could reach if it broke out of the box and took over the process: the bytes
of the one file it was started from, its window and the processor. No folder, no clipboard, no account name, no network, no other program.

`tests/test_box.py` boots a NeOS with three programs in its home folder and does it by hand: run, crash, Stop, close while running,
refused from Quarantine, the sample. A program on the drive has to come from somewhere: until NeOS can download or read a USB stick's
files into the home folder, the only programs there are the ones a test build puts there (`NEOS_SEED`, `tools/genseed.py`).

## W.3: what the user allows

Program Check has a third tab, **You allow**. So far it holds one switch, off at first: **Keep files in a folder of its own**. Switched on, the
program finds a folder at `C:\Program`; for the user it is `Programs/<name> <8 digits>` in the home folder, with what the program saved in it.

* **For exactly one file.** The choice is kept under the SHA-256 of the program's bytes in `Programs/permissions.txt`, one readable line for each
  program. A program that changed by one byte is another program: off again, and with another folder.
* **The desktop decides, not the box.** When the box's process starts, the desktop looks the program up, and gives the process that one folder and the
  right to read and change files in it. After that the check is the one every NeOS program with a folder goes through (`ud_ino`). A program that
  broke out of the box into its host would have that folder and no more.
* **It cannot fill the drive.** 8 MiB in 200 files and folders, and never the last twentieth of the drive (`ud_fits`). It cannot read what lies
  behind the end of a file either, where the leavings of other files are.
* **Without the switch** every request is refused as Windows refuses it (error 5, access denied), and the window says that the program asked.

**Calling home.** There is no network in the box, and its process has no right to one. A program that asks is told what a PC without a connection
tells it (43 functions of Winsock, WinINet, WinHTTP and URLMon; Winsock also by number, as many programs import it), so it can go on. The window
shows the first place it wanted to reach and how often it tried. `tests/win/net.c` tries seven ways.

## W.5, first piece: floating point

Every 64-bit Windows program uses the SSE registers, and NeOS, being P-Type, never did: they were switched off. Now
(`kernel/fpu.p`) every processor has them on, without AVX, and they belong to one thread at a time. A ring 3 thread that does
not own them runs with them closed; its first use is an exception, which stores the owner's registers, loads this thread's own
(clean ones the first time) and hands them over. The thread then stays on that processor. So no program can read what another
left in them, and programs that never use them pay nothing.

Measured in every kernel start: two hosts run `fp.exe` at once, four million steps in the registers each, and both must reach
the exact bits worked out beforehand; the registers change hands about ten times on the way. With the closing taken out, both
come out wrong, so the check can fail.

## W.5, second piece: the thread block

A Windows program reads some things without asking, through the GS segment: its thread block, which names itself, the ends of
its stack and the process block, which says where the program stands. Every C library begins there. The kernel kept its own
processor number in the GS base; it is now in `IA32_KERNEL_GS_BASE`, and the GS base belongs to the ring 3 thread that runs:
0 for every NeOS program, and for a guest what its host names at `enter` (an address in the process, or it is refused).
`box/win.p` lays the two blocks behind the stubs. `teb.exe` checks them from inside and leaves with 7.

## W.5, third piece: memory, identity, time

The functions the box answers are listed in `box/win_api.txt` (25 so far); `tools/genwin.py` makes the table from it. New:
`GetProcessHeap`, `HeapAlloc`, `HeapFree`, `HeapReAlloc`, `HeapSize`, `VirtualAlloc`, `VirtualFree`, `GetLastError`,
`SetLastError`, `GetCommandLineA/W`, `GetModuleHandleA/W`, `GetCurrentProcess`, `GetCurrentProcessId`, `GetCurrentThreadId`,
`GetTickCount`, `GetTickCount64`, `QueryPerformanceCounter`, `QueryPerformanceFrequency`, `Sleep`.

The heap is more pages of the same box, asked of the kernel a megabyte at a time (at most 16 MiB) and cut into blocks by the
host; the list of blocks is the host's own. Memory at an address of the program's choosing is not given. `mem.exe` checks from
inside: blocks are apart, zeroed when asked, kept across a resize, used again after being given back (2,000 blocks of 64 KiB
one after the other), refused when too large; the clock moves across a `Sleep`.

## W.5, fourth piece: the C library

A program written the ordinary way asks for `msvcrt.dll`, the C library of Windows. NeOS has no such file and carries no
Microsoft code: the functions are answered by the host in P-Type like those of Windows itself (`box/win_crt.p`), 76 now in the
list. They are the ones a C compiler's start-up code and a `printf` need: arguments and environment, the three standard
files, `malloc` and its family, `memcpy` and its family, locks (the seventh piece), text between bytes
and 16-bit letters, `fputc`, `fwrite`, `puts`, `exit`. Three names are places and not functions (`_fmode` and two more): the
program reads those in a page the host filled. `_initterm` runs the program's own start-up functions: the host hands the
processor to each inside the box and gets it back when it returns.

`cprog.exe` is twelve lines of C with `main`, `malloc`, `strcpy` and
`printf("Hello from %s: %d %4.2f %s|%-6x|%c\n", ...)`, built by mingw-w64 with nothing special. In the box it writes
`Hello from printf: 1 3.14 program.exe|ff    |z` and returns 7, checked in every kernel start.

What is still missing for real command-line tools, in the order planned: files (inside the one folder the program is given),
standard input, arguments from the person, the environment, `fprintf` and `sprintf` on the host side, more than one thread
(files, printing and threads have come since, below), and loading a second module. A program that names a function not in the list still starts; it is closed, with the name, only
when it calls it.

## W.5, fifth piece: files

`box/win_file.p` answers 47 functions: `CreateFile`, `ReadFile`, `WriteFile`, positions, sizes, `MoveFile`, `DeleteFile`, folders, `FindFirstFile`, and
`fopen` with its family, where a text file has Windows' line ends. Capitals make no difference in a name, `..` stops at the folder, and any other
drive or folder is not there. `tests/win/files.c` goes through them in the order a program would, compares each answer with what Windows
documents, and tries nine paths out of the folder; `tests/win/fill.c` tries to fill the drive. Both run in `tests/test_box.py`.

Not as on Windows: names have at most 31 letters, files carry no dates, fifteen can be open, and a file that is open cannot be watched or locked.
A program that is stopped keeps what it had written.

## W.5, sixth piece: printing, numbers, text

`box/win_text.p` answers the `printf` family, `atoi` and `strtol` with their relatives, the string and letter functions, and `qsort`, which runs the
program's own comparison inside the box. A number with a point is written from its exact decimal value and rounded once. `tests/win/text.c` checks
each against what `msvcrt.dll` gives, and compares some 2,700 numbers and formats with the compiler's own `printf`, which is part of that program.

Not there: `%a` and the calendar (the functions of `math.h` came with the ninth piece). `%n` is not carried out, on purpose.

## W.5, seventh piece: threads, locks, time

`box/win_thr.p`. A program may have 32 threads. They share the one processor its box has, so two never run in the same moment, and the kernel knows
nothing of them: the host keeps each thread's registers and changes threads when one waits, ends, gives way, or has had five ticks. The floating
point registers are the process's and the host never touches them, so a stub of four instructions inside the box stores one thread's and loads
another's. Each thread has its own block (error number, `TlsAlloc` places, the thread data a compiler lays out in `.tls`) behind its own stack.

Answered: `CreateThread`, `_beginthreadex` and their relatives, `WaitForSingleObject` and `WaitForMultipleObjects`, events, mutexes, semaphores,
critical sections, `SRWLOCK`s, condition variables, `TlsAlloc`. What is given back or signalled goes to a waiting thread at once, so two `SetEvent`s
let two threads go. When all wait, the box sleeps and Stop still works. A function of the program that the host runs (`qsort`'s comparison) may
wait too, and several threads may be inside one; they come back in the order last in, first out.

`QueryPerformanceCounter` counts ten millionths of a second from the processor's own counter, its rate measured once against the kernel's clock.
`Sleep` and `GetTickCount` have steps of a hundredth of a second. The date is the one NeOS shows; the box takes local time for world time.

`tests/win/threads.c` tries all of it: with the change of floating point registers taken out, its sums come out wrong and it says so.

Not there: names shared between programs (a name given to an event or mutex is not looked at), priorities (accepted, without effect),
the program's own functions at a thread's start and end (TLS callbacks, `FlsAlloc`'s), `WaitOnAddress`, `InitOnce`. A thread's stack has at most
1 MB and no guard below it: one that runs over damages the program's own memory. A thread that ends itself inside a function the host runs closes the program.

## W.5, eighth piece: typing, arguments

A program that asks for input gets what the person types into its window. The line is changed in the window and goes to the program with Enter;
Ctrl+Z on a line of its own ends the input. While a program waits, the window says so, Stop works, and its other threads go on: the thread that
asked is put aside, and when a line comes its question is asked again from the start, so nothing is half read (`box/win_in.p`).

Answered: `scanf`, `fscanf`, `sscanf` with widths, `%[...]`, `%n` and all sizes, `getchar`, `gets`, `fgets`, `fread` and their relatives on standard input,
`ReadFile`, `ReadConsoleA/W`, `WriteConsoleA/W`, `GetConsoleMode`. Numbers with a point are rounded once from their exact value. `atof` and
`strtod` give their answer in a floating point register, which the host never touches: the stub the program calls puts it there.

`run program.exe one "two words"` in the Terminal starts a program with arguments, cut as Microsoft's start-up code cuts them, at most 240 letters.
They are told once, to the one window that opened for them. A program started from Program Check gets none.

`tests/win/typed.c` checks all this with what `tests/test_box.py` types, with 16 hard numbers and 400 random ones, each as a double and a float.

Not there: `ReadConsoleInput`, colours and places on the screen, letters beyond the plain ones (shown as ?), a file as standard input.

## W.5, ninth piece: mathematics, the environment, single keys

**Mathematics** (`box/win_math.s`): 90 names, from `sin` to `fpclass`, most of them also for short numbers. They run inside the box as the program's
own code and ask the host nothing, so a loop with a million sines costs no questions. The work is done in the 80-bit registers and
rounded once at the end. `tests/test_winmath.py` runs the same bytes on the build machine and holds each function against the C library there over
2,500 to 15,000 numbers, special ones included: at most one step of the last bit apart. Turns (`sin`, `cos`, `tan`) of numbers past 2^31 are only close,
because pi is kept to 130 bits below that and to 64 beyond. `errno` is not set by a wrong argument; the answer is no number, as on Windows.
`tools/genmath.py` turns the file into `box/win_math.p`.

**The environment** (`box/win_env.p`) is the same for every program and says nothing about the person or the machine: the name in it is `user`, the
computer is `PC`. What a program changes is its own and gone when it ends. It says it stands at `C:\Program\program.exe`, on Windows 10.

**Single keys**: once a program calls `_getch` or `_kbhit`, each key goes in as it is pressed, an arrow as two letters as on Windows; when it asks for
a line again, lines are back. `system("pause")` waits for a key and `system("cls")` empties the window. Every other command gets the answer 1:
there is no command prompt in the box and no second program.

`tests/win/asks.c` checks all three.

## Planned: the network switch (nothing of it is built)

Written down after reading 0.15.0. The names are what the code has today; the rest is a proposal.

1. **The switch.** A second permission beside files in `apps/perm.p`: bit 2, a word of its own in `permissions.txt`. `bp_get` and `bp_set` know one word a
   line today, so both have to read and write several, and lines already on a drive must stay good. Program Check gets a second row on its third tab.
   Off at first, kept under the SHA-256 of the file, so a changed file is off again.
2. **Who connects.** Not the box. Its process keeps the one right `bx`. It asks the desktop, which looks the permission up for the file the process was
   opened for (`ud_box_give`), and the network thread (`net_thread`, `boot/os.p`) makes the connection with `nc_resolve`, `nc_tcp_connect`,
   `nc_tcp_send` and `nc_tcp_recv` (`kernel/netcli.p`), as it does for the browser's pages. That thread serves one page at a time, so sockets need short
   turns that never wait, or one slow program holds up the browser.
3. **What is allowed.** Outgoing TCP and names. No listening and no UDP at first. Addresses of the PC itself and of the home network refused (10/8, 172.16/12,
   192.168/16, 169.254/16, 127/8), checked on the number after the name is resolved, so that a name cannot lead there. At most 8 connections a program,
   closed when its process ends.
4. **The list.** For each program: name or address, port, bytes sent and received, when. Counted by the desktop, which the program cannot reach, shown
   in the box's window while it runs and kept beside `permissions.txt`.
5. **The box's side** (`box/win_net.p`): `connect`, `send`, `recv`, `select`, `getaddrinfo`, `closesocket`, with waiting done as for typing
   (`wq_wait`, the question is asked again). WinINet and WinHTTP over HTTPS could go through the browser's way (`webp_round`), which checks certificates.
6. **Tests.** `tests/win/net.c` as it is must still be refused with the switch off; a second program that reaches a server of the test's with it on, is
   refused a home address, and is found in the list with the right numbers.

Still to read: how `net_thread` shares its turns, and what a raw connection means for rule 7 when the program encrypts: then the list can say where and how
much, not what.

## Rules this holds to

* Rule 2: a Windows program is not a change to the system. It never gets a system slot, a driver or a right outside its box.
* Rule 7: a boxed program has no network until Hugo switches it on for that program, and what it sent to whom is listed.
* Rule 8: "faster" and "rebuilt" are numbers measured against the original, published as they are.
* Hugo's own licensed copy of Windows is needed for W.6. NeOS carries no Microsoft code: the functions of W.4 and W.5 are written here.
