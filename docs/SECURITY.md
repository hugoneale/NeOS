# NeOS security: what is defended, by what, and what is not yet

This page is the one place that says what NeOS protects against today, which test proves it, and what is still open, in the order it will be
closed. It is rewritten with every change to that. A line here that no test backs says so.

## Who NeOS defends against

| Who | What they can do | State |
|---|---|---|
| Someone who finds or steals the PC, switched off | read the drive in another machine | **Defended.** The NeOS volume is sealed (NeSecure: Argon2id, ChaCha20, a tag on every block; [NEBOOT.md](NEBOOT.md), [STORAGE.md](STORAGE.md)). They get the boot partition, which holds nothing private |
| Someone who gets at the PC for a while and gives it back ("evil maid"), or another system started on the same PC | change the unsealed boot partition so that the next start runs their code and takes the password as it is typed | **Defended on UEFI PCs with Secure Boot on and NeOS's certificate enrolled** (below). Without Secure Boot, and on every BIOS PC, only an accidental or clumsy change is caught |
| A program run inside NeOS | read or change what it was not given | **Partly.** A program in `/apps` runs in ring 3 and gets files and windows only by permission ([PROGRAMS.md](PROGRAMS.md)). Only the Calculator is such a program today |
| A file or a network peer that is built to break the code reading it | take over whatever reads it | **Open, smaller since release 4.** The network stack reads frames in a process of its own (the network service). TLS, certificates and the text of a fetched page are still read on the kernel's side, by the network thread: `fetch` (release 5) is the first thing that reads what a stranger's server sends. Every access there is bounds-checked by the language and the tests feed it 500 damaged chains and malformed pages, so a fault should stop NeOS rather than be taken over, but it would stop all of NeOS. Pictures, Wi-Fi and USB are read inside the kernel too |
| Someone who gets a bad update onto the machine | replace the system | **Open, because there are no updates yet.** The signed start already refuses a system file its key did not sign |

## The signed start

```
PC firmware --(Secure Boot: NeOS's certificate)--> GRUB --(NeOS's public key, inside GRUB)--> /boot/neos.bin --(password)--> the sealed drive
```

On an installed drive the boot partition holds these files and nothing else:

| File | What | Checked by |
|---|---|---|
| `/EFI/BOOT/BOOTX64.EFI` | GRUB for UEFI, signed with NeOS's Secure Boot key | the firmware, when Secure Boot is on and `NEOS.CER` is enrolled |
| `/boot/neos.bin`, `/boot/neos-b.bin` | all of NeOS: kernel, NeBoot, desktop, apps. Two slots, a and b | GRUB, each against its `.sig` |
| `/boot/neos.bin.sig`, `/boot/neos-b.bin.sig` | the signatures (OpenPGP, RSA 4096 with SHA-512) | |
| `/boot/neos.env` | which slot is the system, and whether the other is on trial | nothing, and it need not be: it can only choose between signed systems, and only the two words `slot` and `trial` are read from it |
| `/NEOS.CER` | the Secure Boot certificate, for the owner to enrol | nothing: it is public |

GRUB (`tools/mkgrub.py`) is built so that there is nothing on the drive for it to obey:

- Its configuration is inside it, signed. There is no `grub.cfg`; one placed on the drive is never read.
- NeOS's public key is inside it, and signature checking is set to enforce. It loads a system file only with a good signature from that key.
- It has no menu, no editor and no prompt, and loads no module from the drive. When no slot passes the check it says so in plain words,
  waits for Enter and switches off.
- On BIOS the same GRUB sits in the BIOS boot partition. Nothing checks that copy: a BIOS has no way to.

![a changed system file is refused](img/signed-start-refused.png)

`tests/test_signed.py` installs a drive and then, on BIOS and on UEFI, tries on both slots one changed bit in the system file, a changed file with somebody
else's valid signature, the signature removed, and a `grub.cfg` that says not to check. Each must end at the refusal screen with nothing run.
With Secure Boot on it also puts a GRUB that checks nothing in place of NeOS's: the firmware refuses it (and with Secure Boot off that same
GRUB starts NeOS, which is the proof that Secure Boot is the part that matters).

### Two slots and the trial start

This is the boot loader's half of safe updates, and NeOS's confirmation of a good start. NeOS's own half, checking an update and writing it
into the other slot, is the next section.

- The installer puts the same system in both slots, so a slot that is damaged later has the other to fall back on from the first day.
  Each slot owns a fixed 12.3 MB of the partition (6.1 MB on a drive set up before 0.15.0), so an update is written over the old file in place.
- **Trial.** To try a new system, it is written to the slot that is not the system, and `trial=` names that slot. GRUB takes the trial off
  the list, writes that down, and only then starts it. A system that hangs, or a PC that is switched off, has used its one try: the next
  start is the old system, with nobody doing anything. If GRUB cannot write the file, there is no trial.
- **Confirmed.** GRUB tells the system it is on trial. Once the owner has signed in and the desktop is up, NeOS writes its own slot into the
  state file (`upd_confirm` in `boot/upd.p`). A trial that never gets that far, or that nobody signs in to, changes nothing.
- **Passed over.** A slot whose file is missing or fails its signature is skipped for the other one, in the same start.

`tests/test_slots.py` plays NeOS's part from outside: an update on trial starts once and is gone from the list before it runs; unconfirmed,
the next start is the old system; a confirmed slot stays; a damaged update or a damaged system slot falls back at once; with both damaged
nothing starts; a state file that is missing, rubbish or full of commands starts slot a and runs nothing. It then starts NeOS itself on
trial: switched off at the sign-in screen, slot a is still the system; signed in, the new slot is.

### NeOS updates itself

`update` in Terminal looks at the start of every other drive for an update package, checks it, and writes it into the slot NeOS does not
run from (`upd_apply` in `boot/upd.p`). The running slot and the owner's files are never written to.

- **The package** (`tools/mkupdate.py SYSTEM NUMBER OUT`) is one file written raw to a drive: a heading of 96 bytes with the build number,
  the length and the SHA-512 of the system file; an Ed25519 signature of that heading; the OpenPGP signature GRUB will check; the system file.
- **Checked before anything is written.** The heading must be signed with the update key this system was built with (`build/updkey.p`, made
  by `tools/genupd.py`). Its build number must be higher than the running system's, so an older signed system offered again is refused.
  The file must fit the slot, and its SHA-512 must be the one in the heading.
- **Checked again after writing.** The slot is read back from the system drive and hashed. A drive that answers differently the second time,
  or a sector that did not take, ends there and no trial is set.
- **Then one trial.** The state file gets `trial=` for the new slot, last of all. From there it is the trial start above: GRUB checks its own
  signature, a system that does not reach the desktop is gone at the next start, and one the owner signs in to becomes the system.
- **Two signatures, two keys.** A package needs the update key to be written and the OpenPGP key to be started. Either alone gets nowhere.

`tests/test_update.py` types `update` in a running NeOS with the package on a second drive: no package, a package signed by somebody else,
a heading changed after signing, the same and an older build number, one changed bit in the system file, and a length past the slot are each
refused with the drive unchanged. A good package lands byte for byte in the other slot, starts once on trial and falls back unconfirmed.
Then NeOS itself, one build on, is written by NeOS, started on trial, signed in to with the same password, and is the system.

What it does not do yet:

- **Fetch.** The package comes on a drive, not over the network. The same check works for a downloaded package once there is a place to put it.
- **Not from a file.** The package is a whole drive (SATA, NVMe, IDE, or a USB stick: `tests/test_update.py --usb`) written with the package from its first sector on, not a file on a stick that holds other things.
- **Ed25519 only.** ML-DSA beside it, so that a forged update also needs a break of the post-quantum scheme, is still open.
- **The counter lives in the system.** The number compared against is the running system's own. GRUB still starts any system its key ever
  signed, so someone who can write to the drive directly can put an old one back. Closing that needs the TPM (step 6).
- **Only the system file.** The asset pack and GRUB itself are not updated this way.

### A damaged slot is mended

When the system's own slot is missing or fails its signature, GRUB starts the other one and tells NeOS so ("fallback"). The PC works,
but it has one good system where it had two. As soon as the drive's password is in, Bedrock comes up by itself instead of the start
menu, in repair mode: Wrench writes the slot NeOS runs from, which GRUB has just checked, over the damaged one, with its signature and
its length, and reads it back (`upd_heal` in `boot/upd.p`). Then NeOS starts, without a key being pressed. The owner's files are not
touched, and a start with both slots whole writes nothing. If Bedrock could not do it, NeOS tries once more after sign-in.
`tests/test_update.py` changes one bit of the system's slot and finds both slots equal and signed before the sign-in screen.

With both slots damaged nothing starts and the screen says so; then the disc below is the way back.

### The watchdog of the start

A signature says the system file is the one NeOS made, not that it starts on this PC. So GRUB counts, in the same state file, how often
the system slot was started without getting as far as its first screen: `tries=1`, then `tries=2`. NeOS takes the count off when the
first screen is built, before anyone has typed anything (`upd_alive`), so switching the PC off at the password does not count. With two
such starts behind it, GRUB starts the other slot instead and says "watchdog", and Bedrock puts the slot that does not start back from
the one that does, as for a damaged one. A trial start is not counted: it has its own rule. If the state file cannot be written,
nothing is counted and the start goes on as before.

`tests/test_slots.py`, on BIOS and UEFI: NeOS started three times leaves no count; a signed system that never reports is started twice
and passed over on the third start; and then both slots hold the system that starts.

What it does not catch: a system that gets to its first screen and fails after it, and two starts cut short by hand within the first
seconds, which look the same as a system that hangs and cost a confirmed update (the older system is put back).

### Signed packages

Everything in the system image is covered by the signed start. A program, a driver, a model or an agent that comes from anywhere else
has one way in: a package (`tools/mkpkg.py`, checked by `pkg_check` in `kernel/pkg.p`).

- **The package** is a heading of 256 bytes and a payload. The heading names the kind, the version, the name, the rights the program may
  ask for, the folder its file rights hold for, and the SHA-512 of the payload. It is signed with NeOS's package key (Ed25519, a key of
  its own in `tools/bootkeys.py`, apart from the update key).
- **Nothing is believed before the signature holds.** Then the payload's hash, then the fields: a kind or a right this system does not
  know is refused even when signed.
- **Rights come from the heading and nowhere else.** `pkg_start` gives the new process exactly the rights the signed heading names. The
  desktop checks every request against them (`kernel/usrv.p`), so what a package did not declare is refused when it asks.
- **One check for everyone.** Drivers that are loaded as modules use the same call, with the PCI class they may drive in the heading.

The kernel's self tests (`tests/test_kernel.py`) take a good package, then refuse it with one bit changed in the program, in the heading
and in the length, signed with somebody else's key, and signed but naming an unknown right. A program started from a package with no
rights is refused everything it asks for; one with two rights has those two.

What it does not do yet: nothing installs a package from the user's files or the network. The apps NeOS brings are still part of the
signed image, not packages. There is no way to withdraw a package that turned out to be bad, and the signature is Ed25519 only.

### Putting NeOS back from the disc

When the refusal screen says to start from the NeOS disc, the disc can now do what it says without costing the files. The installer sees
that a disk already holds NeOS (its two partitions in their places and a NeSecure header) and takes a second word at the question that
used to offer only ERASE: **REPAIR**. It writes the boot loader, the boot partition with both slots, the assets and Bedrock again, and
nothing else. The partition table, the NeSecure header and the sealed volume are not written to, so the password, the account and every
file are as they were. On a disk without NeOS the word is not offered and changes nothing.

![the installer offers to repair a disk that holds NeOS](img/installer-repair.png)

`tests/test_repair.py` installs a drive, starts it and makes an account, then overwrites the boot loader in both its places and the whole boot
partition with random bytes. The drive no longer starts. After REPAIR every sector that must be kept is byte for byte the same, the drive starts
on BIOS and UEFI, the old password opens it and the account made before signs in.

What it does not do: it trusts the disc (a repair with a forged disc is an installation of the forger's system, as any start from a forged
disc is), and it replaces both slots at once, so it is for a drive that does not start, not a way to try a new version.

### The drive tied to this PC's TPM

The signed start stops a changed system file. On a PC with Secure Boot off, somebody who can write to the drive can still replace the boot
loader itself, and the drive's password would open the drive for whatever that one starts. A TPM closes that. It is off until the owner
types `tpm on` in Terminal, and needs a TPM 2.0 and a PC that starts through UEFI.

- **Two halves.** With it on, the key that opens the drive is made from the password and from a secret the TPM holds. Neither is enough
  alone. A copy of the drive cannot be opened by guessing the password somewhere else, and the PC does not open without the password.
- **Only after an unchanged start.** The firmware measures the boot loader it starts (PCR 4) and the state of Secure Boot (PCR 7) into the
  TPM, and the TPM gives its secret only when both are as they were. The boot loader starts nothing without NeOS's signature, so these two
  stand for the whole start. An update of NeOS replaces the system file, not the boot loader, so nothing has to be sealed again after it.
- **Once in a start.** When the drive is open NeOS closes PCR 4 (`tpm_close`): nothing that runs later gets the secret out again.
- **When something changed,** the right password is answered with "The start of this PC was changed. Type the recovery key." The recovery
  key does not go through the TPM. It opens the drive, asks for a new password and lets the TPM go; `tpm on` ties the drive to the start as
  it is then. That is why `tpm on` asks for a recovery key first, and why Settings does not remove the key while the TPM is in use.
- **Asked now, done at the next start.** Both `tpm on` and `tpm off` need the password's key, so they happen when it is next typed. The
  request waits in the drive's header under a seal made with the drive's own key, so somebody who can only write to the drive cannot ask.
  Before the header is changed, NeOS gets the secret back from the TPM once; a TPM that cannot do it changes nothing.

`tests/test_tpm.py` does this on UEFI firmware with an emulated TPM, for both kinds of interface (TIS and CRB): the password alone gives an
independent reader of the header the wrong key; a boot loader with one changed letter, the drive in another PC and in a PC without a TPM
are refused; the other system slot opens; a forged request to let go is not obeyed; the recovery key and `tpm off` give the drive back.

What to know before turning it on:

- **A firmware update, a change to Secure Boot, putting NeOS back from a newer disc, or a start from another drive first** can change the
  measurements. Then the recovery key is needed. Type `tpm off` and restart before doing any of these on purpose.
- **It proves the start to the drive, not to the owner.** A copied password screen on a changed boot loader can still collect the password;
  it is of no use on a copy of the drive, but it is to somebody who takes the PC too.
- **A header copied before `tpm on`** still opens with the password alone. The drive's key itself is not changed by turning it on.
- **A separate TPM chip talks to the processor over wires that can be listened to.** Somebody with the PC open could read the TPM's half;
  the password's half is still missing. TPMs inside the processor have no such wires.
- **Some PCs' TPMs are not reached:** those whose firmware wants to be called for each command (start methods other than 6 and 7).
- It has run on an emulated TPM only, never on a real one.

### Turning Secure Boot on

NeOS is not signed by Microsoft, so a PC as delivered refuses it while Secure Boot is on. The owner makes NeOS trusted on their own PC:

1. Install with Secure Boot off.
2. In the firmware's set-up screens, under Secure Boot, choose the custom or key management mode and enrol `NEOS.CER` from the "NeOS start" partition
   as a signature (db) key. To make the PC start nothing but NeOS, make it the platform key (PK) and key exchange key (KEK) as well.
3. Turn Secure Boot on, and set a firmware password so that nobody else can turn it off again.

Step 3 matters as much as step 2: with no firmware password, someone at the keyboard switches Secure Boot off and the chain starts at nothing.

### The keys

`tools/bootkeys.py` holds all four: an OpenPGP key that GRUB checks the system file with, an X.509 certificate that the firmware checks GRUB
with, an Ed25519 key that NeOS checks an update with, and another that it checks a package with.

- **A build without `NEOS_KEYS`** makes its own pair in `build/keys` and is a development build. Its drives start only what that build signed.
- **A release** is built with `NEOS_KEYS=/path/to/folder`. That folder is the most valuable thing NeOS has: whoever holds it can sign a system
  that every installed PC will start. It belongs on an encrypted drive that is not connected to a network, never in the repository and
  never in a build service's settings. New release keys are made only with `NEOS_KEYS_NEW=1`, so a mistyped path cannot quietly make a second set.
- There is no way yet to withdraw a key. A signed system that turned out to be bad is passed by with a higher build number, which a running
  NeOS will not go back below; GRUB by itself would still start it (see the limits of updates above).

### What the signed start does not do

- **BIOS PCs, and UEFI PCs with Secure Boot off.** Someone who can write to the drive can replace GRUB itself. The signature check then stops
  only changes made by accident or by someone who did not think of that.
- **The ISO.** The disc's own GRUB is the ordinary one with a menu. Whoever can start a PC from a disc of their choice can start anything;
  what matters for the disc is that the download is the real one, so a release publishes its SHA-256.
- **An older signed system.** GRUB accepts any `neos.bin` its key ever signed, so a signed but faulty old version can be put back. NeOS itself refuses to
  write an older one (above); a counter GRUB cannot be made to forget needs the TPM (step 6).
- **RSA is not safe against a large quantum computer.** GRUB can check nothing else today. A forged signature needs such a computer at the time of
  the attack, so nothing recorded now is at risk later. The design document's ML-DSA is for the update format (step 2), which NeOS checks itself.
- **Proof to the owner.** The password screen cannot show that the start was checked: a changed system would show the same. The TPM can keep the
  drive shut after a changed start (above), but it does not tell the owner that before the password is typed.
- **Real hardware.** All of this ran in QEMU with OVMF. Firmware set-up screens differ from maker to maker.

## What is next, in order of risk

| # | Step | Why here | Check |
|---|---|---|---|
| 1 | Signed start | Without it the drive's password can be taken by changing one unsealed file | done: `tests/test_signed.py` |
| 2 | Updates. **Done: two system slots and a trial start that goes back by itself, in the boot loader (`tests/test_slots.py`).** **NeOS confirms a good start.** **The disc repairs a drive and keeps the files (`tests/test_repair.py`).** **NeOS checks a signed, numbered package and writes it into the other slot by itself (`tests/test_update.py`).** Open: fetching over the network, and ML-DSA beside Ed25519 (a package can come on a USB stick now) | No update path means a fault found later cannot be fixed on installed PCs, and an unsigned one would undo step 1 | a broken update returns to the old system with files intact; a changed, wrongly signed or older package is refused |
| 3 | The processor's own guards (SMEP, SMAP, UMIP), random placement of the kernel and of programs, and every system call's arguments checked by one routine | Cheap, and it turns many faults from "take over" into "stop" | **The guards are on** where the processor has them (`cpu_guards` in `kernel/vm.p`; `tests/test_kernel.py` and `tests/test_programs.py` run with them). **One routine checks memory handed in by a program** (`urange` in `kernel/proc.p`, asked by `ucopy_in` and `ucopy_out` in `kernel/usrv.p`, which every call that copies goes through, `write` included): the range must lie wholly in the program's half, must not wrap, and must fit the kernel's own buffer; `user/tricks.p` tries thirteen ways round it in `tests/test_kernel.py`. **A program's stack and its memory from mmap start at a random page**, 14 bits each, new at every start. Still open: the program's code and the kernel itself lie at fixed addresses, because the compiler makes code for one address; moving them needs position-independent code from P-Type first |
| 4 | Picture decoding, then the network stack and TLS, then the file system and drivers, moved out of the kernel into programs with only the permissions they need | These read what strangers send. Today a fault in any of them is a fault in the kernel | kill the service: it starts again and nothing else stops (roadmap 3.4) |
| 5 | Recovery: check the system slot against its signature, restore it from the other slot, keep the files. **From the disc: done. By Bedrock itself, before sign-in, when one slot is damaged or does not start twice: done (`upd_heal`, the watchdog; `tests/test_update.py`, `tests/test_slots.py`).** Open: with both slots damaged, start Bedrock from the drive instead of only saying so | The way back when 1 to 4 fail | damage the system slot: NeOS starts Bedrock by itself and recovers |
| 6 | TPM: the drive key bound to an unchanged start, and the start-up screen able to prove it. **The key: done, off unless the owner turns it on (`tests/test_tpm.py`).** Open: proof to the owner, a real TPM, and a counter against putting an older signed system back | Closes the gap that is left on PCs where Secure Boot can be turned off | a changed GRUB cannot unlock the drive even with the right password typed |
| 7 | A review of NeSecure and the crypto by someone outside | Everything here was written and checked by the same hands | their report |

Steps 3 and 4 touch the kernel and the drivers, which the real-hardware work is changing too: each is agreed with that work before it starts.
