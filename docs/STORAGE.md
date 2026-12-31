# NeOS storage (0.3): drivers, encrypted volume, NeFS, VFS, settings and accounts

All of it is P-Type, built by the self-hosted `pc` into the kernel image (`tools/build.sh`). Tests boot QEMU:
`python3 tests/test_storage.py [virtio|ahci|nvme]` (about 40 s for all three) and `python3 tests/test_kernel.py`.

```
 settings.p   /etc/settings, /etc/accounts          saved settings and accounts
 vfs.p        paths, 16 open files, mkdir/unlink/rename/readdir/stat      the call surface for services and the shell
 nefs.p       NeFS: inodes, directories, block map, bitmap, format, mount
 nefs_blk.p   4 KiB blocks, read cache, transactions, redo journal, replay
 vol.p        the NeSecure volume: unlock, ChaCha20 per sector, seal a drive
 blk.p        block devices, bounce buffer, chunking          pci.p  PCI config space and scan
 virtio.p  ahci.p  nvme.p     the three controller drivers (polled DMA)
```

## Block drivers (WS2)

`pci_scan` lists the functions on buses 0-7. Each driver finds its device by class or id, enables bus mastering and
registers a row in the block table (`blk_add`). `blk_rw dev write lba sectors buf` moves 512-byte sectors in chunks of
at most 16 through one physically contiguous bounce buffer below 4 GiB, so every controller can DMA to it.

| driver | device | how |
|---|---|---|
| `virtio.p` | virtio-blk (transitional, `0x1af4:0x1001`) | legacy I/O-port registers, one split virtqueue, header + data + status descriptors |
| `ahci.p` | AHCI SATA (class 01:06) | ABAR MMIO, command list, received FIS, one command slot, READ/WRITE DMA EXT, IDENTIFY for the size; two ports |
| `nvme.p` | NVMe (class 01:08) | admin queue and one I/O queue pair of 16 entries, namespace 1, 512-byte LBAs, PRP1/PRP2 |

Every driver waits in time, not in rounds of a loop: up to about 20 seconds for a command, since a drive that spins up again or
has much to put away is slow and not broken (`tests/test_slowdrive.py`). No driver confirms each write. `blk_flush` does it for all
drives, the old-style IDE ones too, where the order counts: around the journal, and before the header says how far encryption is.

All three poll for completion with interrupts off for the duration of one transfer. Interrupt-driven completion, MSI-X,
multiple queues, 4 KiB-sector NVMe formats and hot plug of these three are not done.

A USB drive (a stick, a disk in a USB case, a card in a USB reader) is a fourth kind of row in the same table, kind 7, driven by
`kernel/usbms.p` on top of the USB core: see [USB.md](USB.md). It can be pulled out and put back while it is in use.

## The encrypted volume (WS3)

The header (sector 0) is NeSecure's: magic `NESECV01`, KDF rounds, volume sectors, salt, verifier, and the master key wrapped by the
password key. The kernel links `boot/crypto.p` itself, so a drive sealed by NeBoot unlocks in the kernel and the reverse.
The volume's sectors start at LBA 32912 and are in one of two formats.

**Format 1, as NeBoot seals a new drive.** Each sector is XORed with ChaCha20 keyed by the master key, nonce `(sector, 0)`. Writing a sector
twice would reuse the keystream, and tampering is not seen, so it is only used once, for the first encryption.

**Format 2, what NeFS lives in** (`vol2_*` in `kernel/vol.p`; header word 14 is 2). XChaCha20-Poly1305 with a fresh nonce for every write:

* 33 blocks of 4096 bytes are one block of entries and the 32 data blocks it describes, so 3 % of the volume is overhead.
* An entry has two slots: mount id, write number, generation, tag. Each mount draws a random id, and the key is `HChaCha20(SHA-256(master, "NeOS volume v2"), id)`.
* The tag covers the block's contents, its number and its generation. A changed or moved block reads as an error, never as data.
* A write replaces the older slot, then writes the data. After a power cut between the two, the data still opens with the other slot.
  A data block cut off half way reads as an error; the journal covers this for metadata.

`vfs_format` seals a blank drive and formats it; `vfs_mount` unlocks and mounts; `vfs_adopt` takes over the volume NeBoot unlocked. It makes a
fresh file system only on a volume that has never held one. **A sealed volume that does not open is reported and left alone, not formatted.**
Drives with a format 1 NeFS from before 22 December 2026 still open, unchanged; reformat them to get format 2.

Bedrock checks a used drive the same way: every block the file system stands on must open with its tag (`os_vol_check` in `boot/os.p`).

**Size.** NeBoot and the installer seal 4096 sectors. When NeOS first puts its file system on the volume, `vol_grow` extends it to the end of
the partition or disk (`os_store_dev` in `boot/os.p` finds where that is) and records the new size in the header. On the ISO's RAM disk it grows to 32 MiB, or less on a PC with little free memory (`ram_sectors`, `boot/ramfar.p`).

**What it does not do.** Putting back an older copy of the whole drive, or of a block together with its entry, is not noticed. On a processor without RDRAND, keys and mount ids
come from TSC timing alone, which is weak entropy.

## NeFS v1

4 KiB blocks. Block 0 superblock, blocks 1-17 journal (header plus up to 16 blocks), then the allocation bitmap, the
inode table (128-byte inodes), data. 10 direct pointers, one indirect and one double-indirect block per inode (files up
to about 1 GiB). A directory is a file of 64-byte entries; names up to 47 bytes. Inode 1 is the root.

**Crash consistency.** One VFS call is one transaction: every metadata block it changes is collected (at most 16),
written to the journal with a checksummed header, applied in place, and the header is cleared. A power cut before the
header is written loses the call whole; after it, the next mount replays the journal. File data blocks are written
before the commit that links them (ordered mode); overwriting existing data in place is not atomic. The test stops the
machine right after a commit (`NFS[20]` hook) and checks the replay on the next boot, on all three controllers.

Missing today: snapshots inside the file system (the shell keeps one of the home folder, see below), hard links, symlinks, permissions enforcement (uid and mode
are stored, not checked), a real-time clock (mtime counts ticks since boot), extents, TRIM, online resize, `fsck`.
Truncating a file that spans more than about ten bitmap blocks (a 1.2 GiB+ volume) fails cleanly with no change.

## VFS

Absolute paths only; `.` and `..` are resolved while walking. `vfs_open path n flags` (`O_READ 1, O_WRITE 2, O_CREATE
4, O_TRUNC 8, O_APPEND 16`), `vfs_read/write/seek/close/size`, `vfs_mkdir`, `vfs_unlink` (files and empty
directories), `vfs_rename` (replaces an existing file atomically), `vfs_stat` + `vfs_stat_get`, `vfs_readdir`,
`vfs_sync`. Errors are negative (see the head of `kernel/vfs.p`). NeFS is the only file system, mounted at `/`.
The VFS keeps its state in statics, so **one caller at a time**: the plan is a file-system service thread that
other threads reach over IPC; until the user-space split (WS1 ring 3) it is called from kernel threads that serialise
themselves.

## Settings and accounts

`set_put key value` / `set_get key` keep text lines in `/etc/settings`; every change writes `/etc/.settings.tmp` and
renames it over the old file, so settings are never half written. Accounts: `acct_req name password`, then
`acct_add uid rounds`, `acct_auth` (returns the uid or -1), `acct_passwd`, `acct_count`. A record holds a per-account
salt and the NeSecure KDF hash; 32 accounts. Both survive reboots (stage 2 of the test).

## A full drive

A changed setting is written as a second copy before the first is let go, so it needs free blocks at the very moment a full
drive has none. Until 29 December 2026 that meant settings, the account and the paired devices' keys stopped being saved once
the drive was full, and nothing said so.

**Room kept back.** NeFS keeps its last 8 blocks (32 KiB; a 32nd of a volume smaller than 1 MiB) for the system's own files:
`/etc` and what is in it, and `/devices` (`vfs_sys_path` in `kernel/vfs.p`, `nf_reserve` in `kernel/nefs.p`). Every other file is
told the volume is full while those blocks are still free, and `vfs_free_blocks`, which the desktop shows, counts without them.
The rule looks at the path's letters, so a path with `..` in it never counts as the system's, wherever it ends. This is a policy
of the allocator and not on the drive: an older drive needs no change, and one already filled to the last block gets its
settings saved again as soon as 32 KiB are freed.

**Nothing half written.** When the second copy cannot be written whole it is removed and the first stays as it is
(`put_atomic` in `kernel/settings.p`, `pst_state_save` in `shell/persist.p`).

**Said in the bell.** The desktop keeps what did not reach the drive at the last try in `SYS_SAVE` (`shell/pstbump.p`): files of
yours, settings or account, and whether the drive is full. The bell shows "The drive is full" with what is not saved and what to
do, or "Changes could not be saved to the drive" when the cause is another; the card goes when its cause does, and a click on the
first opens Disk Utility. Shutting down or restarting with files that are not on the drive is held back once, with the bell's
panel open and the card saying they would be lost; asked a second time, it is done. Files that did not fit are tried again when
something changes and every ten seconds.

**A file of yours stays whole.** The desktop writes a changed file beside the one on the drive, as `/.saving`, and renames it
over it in one transaction (`pst_one` in `shell/persist.p`), so the drive holds the old version or the new one, also after a
power cut. When there is no room for both but the new one fits once the old one is gone, it is written in the old one's
place, as before; a power cut in that case can still leave a part. When it does not fit even then, nothing on the drive is
touched: the version there is the last one that fitted. A `/.saving` left by a power cut is removed at the next start.

**Not done.** Apps are not told at the moment of saving; the bell is where it shows.

Tests: stages 7 and 8 of `tests/test_storage.py` (fill the volume, then a setting and a password, a restart, and room again), on
all three controllers; `tests/test_os_full.py` in the booted desktop, which also grows a saved file past the room left and checks after a
restart that the last version that fitted is on the drive, whole.

## The snapshot of the home folder

A snapshot is the home folder as it was at one moment. Taking one copies nothing. From then on, the first time a file is changed or
deleted, the version on the drive is not given up but moved to the same place under `/.snap`, where no app looks (`snap_keep` in
`shell/persist.p`, called where a file is replaced and where a deleted one is removed). Putting the snapshot back moves those files to
where they were, at the next start and before the files are read, so no app sees half of it.

- **When.** One is taken at the first start of each day, and with `snapshot now` in the Terminal. There is one snapshot: a new one
  gives the old one up.
- **Putting it back.** In Bedrock, "Put my files back" and then "Start NeOS"; or `restore` in the Terminal, which happens at the next
  start (`restore off` calls it off). The bell then says that files were put back, or that there was no snapshot.
- **Room.** What the snapshot holds counts as free room, because it is given up the moment a file needs it: a snapshot never makes the
  drive full, and never keeps a file from being saved.

Limits, as built: one snapshot, of files, not of settings or the account. A file made after the snapshot stays when it is put back, and
if it was changed since, its first version is what comes back. The versions the files had just before putting back are not kept. A
file is not kept when the drive had no room to write the new version beside the old one. Between moving the old version away and
putting the new one in its place lie two steps: a power cut exactly there leaves the old version in the snapshot and the file missing
until it is put back. Files kept on the drive (more than 2 MB: music, films, photos; `shell/bigfile.p`) are changed in place, so a
snapshot does not hold what they were before a change, and one that was moved or renamed stays where it is. A deleted one is held like
any other file, until its room is needed.

Test: `tests/test_os_snap.py` in the booted desktop: a note written over and a picture deleted after a snapshot are back at the next
start, byte count and all, a file made later stays, and a start that was not asked puts nothing back.

## Wiring it into the shell

The shell and NeBoot still run from the loader (`boot/`, PIO ATA, a separate image). To persist the setup guide's
choices, the shell side needs: after NeSecure unlock, hand the password to `vfs_mount 0 pw n` (or the kernel does it
once the shell is a service), then call `set_put` for each Settings row and `acct_add` for the first-time account.
The call surface above is what to link against; the loader cannot call it until it runs on this kernel.
