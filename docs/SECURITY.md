# NeOS security: what is defended, by what, and what is not yet

This page is the one place that says what NeOS protects against today, which test proves it, and what is still open, in the order it will be
closed. It is rewritten with every change to that. A line here that no test backs says so.

## Who NeOS defends against

| Who | What they can do | State |
|---|---|---|
| Someone who finds or steals the PC, switched off | read the drive in another machine | **Defended.** The NeOS volume is sealed (NeSecure: Argon2id, ChaCha20, a tag on every block; [NEBOOT.md](NEBOOT.md), [STORAGE.md](STORAGE.md)). They get the boot partition, which holds nothing private |
| Someone who gets at the PC for a while and gives it back ("evil maid"), or another system started on the same PC | change the unsealed boot partition so that the next start runs their code and takes the password as it is typed | **Defended on UEFI PCs with Secure Boot on and NeOS's certificate enrolled** (below). Without Secure Boot, and on every BIOS PC, only an accidental or clumsy change is caught |
| A program run inside NeOS | read or change what it was not given | **Partly.** A program in `/apps` runs in ring 3 and gets files and windows only by permission ([PROGRAMS.md](PROGRAMS.md)). Only the Calculator is such a program today |
| A file or a network peer that is built to break the code reading it | take over whatever reads it | **Open.** Pictures, the network stack, TLS, Wi-Fi and USB are read by code inside the kernel. One fault there is a fault in everything |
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

This is the boot loader's half of safe updates, and NeOS's confirmation of a good start. NeOS writing an update into the other slot by itself is next;
until then nothing in NeOS starts a trial.

- The installer puts the same system in both slots, so a slot that is damaged later has the other to fall back on from the first day.
  Each slot owns a fixed 6 MB of the partition, so an update is written over the old file in place.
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

### Turning Secure Boot on

NeOS is not signed by Microsoft, so a PC as delivered refuses it while Secure Boot is on. The owner makes NeOS trusted on their own PC:

1. Install with Secure Boot off.
2. In the firmware's set-up screens, under Secure Boot, choose the custom or key management mode and enrol `NEOS.CER` from the "NeOS start" partition
   as a signature (db) key. To make the PC start nothing but NeOS, make it the platform key (PK) and key exchange key (KEK) as well.
3. Turn Secure Boot on, and set a firmware password so that nobody else can turn it off again.

Step 3 matters as much as step 2: with no firmware password, someone at the keyboard switches Secure Boot off and the chain starts at nothing.

### The keys

`tools/bootkeys.py` holds both: an OpenPGP key that GRUB checks the system file with, and an X.509 certificate that the firmware checks GRUB with.

- **A build without `NEOS_KEYS`** makes its own pair in `build/keys` and is a development build. Its drives start only what that build signed.
- **A release** is built with `NEOS_KEYS=/path/to/folder`. That folder is the most valuable thing NeOS has: whoever holds it can sign a system
  that every installed PC will start. It belongs on an encrypted drive that is not connected to a network, never in the repository and
  never in a build service's settings. New release keys are made only with `NEOS_KEYS_NEW=1`, so a mistyped path cannot quietly make a second set.
- There is no way yet to withdraw a key or a signed system that turned out to be bad. That comes with updates (step 2 below).

### What the signed start does not do

- **BIOS PCs, and UEFI PCs with Secure Boot off.** Someone who can write to the drive can replace GRUB itself. The signature check then stops
  only changes made by accident or by someone who did not think of that.
- **The ISO.** The disc's own GRUB is the ordinary one with a menu. Whoever can start a PC from a disc of their choice can start anything;
  what matters for the disc is that the download is the real one, so a release publishes its SHA-256.
- **An older signed system.** GRUB accepts any `neos.bin` its key ever signed, so a signed but faulty old version can be put back. Needs a version
  counter the attacker cannot wind back (step 2).
- **RSA is not safe against a large quantum computer.** GRUB can check nothing else today. A forged signature needs such a computer at the time of
  the attack, so nothing recorded now is at risk later. The design document's ML-DSA is for the update format (step 2), which NeOS checks itself.
- **Proof to the owner.** The password screen cannot show that the start was checked: a changed system would show the same. A TPM that releases
  the drive key only to an unchanged start is the answer (roadmap 4.7).
- **Real hardware.** All of this ran in QEMU with OVMF. Firmware set-up screens differ from maker to maker.

## What is next, in order of risk

| # | Step | Why here | Check |
|---|---|---|---|
| 1 | Signed start | Without it the drive's password can be taken by changing one unsealed file | done: `tests/test_signed.py` |
| 2 | Updates. **Done: two system slots and a trial start that goes back by itself, in the boot loader (`tests/test_slots.py`).** **NeOS confirms a good start.** **The disc repairs a drive and keeps the files (`tests/test_repair.py`).** Open: NeOS writing an update by itself, and one signed package format (Ed25519 and ML-DSA together) with a version counter | No update path means a fault found later cannot be fixed on installed PCs, and an unsigned one would undo step 1 | a broken update returns to the old system with files intact; a changed, wrongly signed or older package is refused |
| 3 | The processor's own guards (SMEP, SMAP, UMIP), random placement of the kernel and of programs, and every system call's arguments checked by one routine | Cheap, and it turns many faults from "take over" into "stop" | **The guards are on** where the processor has them (`cpu_guards` in `kernel/vm.p`; `tests/test_kernel.py` and `tests/test_programs.py` run with them). Still open: random placement and the one checking routine; a ring 3 program that tries each trick is ended and reported |
| 4 | Picture decoding, then the network stack and TLS, then the file system and drivers, moved out of the kernel into programs with only the permissions they need | These read what strangers send. Today a fault in any of them is a fault in the kernel | kill the service: it starts again and nothing else stops (roadmap 3.4) |
| 5 | Recovery in Bedrock: check the system slot against its signature, restore it from the other slot, keep the files. **From the disc: done (above).** | The way back when 1 to 4 fail | damage the system slot: NeOS starts Bedrock by itself and recovers |
| 6 | TPM: the drive key bound to an unchanged start, and the start-up screen able to prove it | Closes the gap that is left on PCs where Secure Boot can be turned off | a changed GRUB cannot unlock the drive even with the right password typed |
| 7 | A review of NeSecure and the crypto by someone outside | Everything here was written and checked by the same hands | their report |

Steps 3 and 4 touch the kernel and the drivers, which the real-hardware work is changing too: each is agreed with that work before it starts.
