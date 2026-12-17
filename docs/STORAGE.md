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

All three poll for completion with interrupts off for the duration of one transfer. Interrupt-driven completion, MSI-X,
multiple queues, 4 KiB-sector NVMe formats, hot plug and USB mass storage are not done.

## The encrypted volume (WS3)

The format is exactly NeSecure's (`boot/crypto.p`, `tests/nesecure_ref.py`): header in sector 0 (magic `NESECV01`,
KDF rounds, volume sectors, salt, verifier, master key wrapped by the password key); volume sector `s` (1-based) lives
at LBA `16528 + s - 1` and is XORed with ChaCha20 keyed by the master key, nonce `(s, 0)`. The kernel links
`boot/crypto.p` itself, so there is one implementation. A drive sealed by NeBoot unlocks in the kernel and the reverse;
the test unlocks a kernel-sealed image with the independent Python reference and decrypts the NeFS superblock with it.

`vfs_format` seals a blank drive (any size; NeBoot itself only encrypts 4096 sectors) and formats it; `vfs_mount`
unlocks and mounts; `vfs_mkfs` puts NeFS on a volume NeBoot sealed. KDF cost is the header's `rounds` (NeBoot: 20000;
tests use 40).

**Not authenticated.** ChaCha20 hides the contents but does not detect tampering; NeFS checksums only its journal.
AEAD (AES-GCM), Argon2id, ML-KEM and ML-DSA are the WS3 items that remain. The salt and master key come from TSC
timing hashed with SHA-256, which is weak entropy: a hardware RNG driver is needed before this protects real data.

## NeFS v1

4 KiB blocks. Block 0 superblock, blocks 1-17 journal (header plus up to 16 blocks), then the allocation bitmap, the
inode table (128-byte inodes), data. 10 direct pointers, one indirect and one double-indirect block per inode (files up
to about 1 GiB). A directory is a file of 64-byte entries; names up to 47 bytes. Inode 1 is the root.

**Crash consistency.** One VFS call is one transaction: every metadata block it changes is collected (at most 16),
written to the journal with a checksummed header, applied in place, and the header is cleared. A power cut before the
header is written loses the call whole; after it, the next mount replays the journal. File data blocks are written
before the commit that links them (ordered mode); overwriting existing data in place is not atomic. The test stops the
machine right after a commit (`NFS[20]` hook) and checks the replay on the next boot, on all three controllers.

Missing today: snapshots (the roadmap's NeoFS v1 promise), hard links, symlinks, permissions enforcement (uid and mode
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

## Wiring it into the shell

The shell and NeBoot still run from the loader (`boot/`, PIO ATA, a separate image). To persist the setup guide's
choices, the shell side needs: after NeSecure unlock, hand the password to `vfs_mount 0 pw n` (or the kernel does it
once the shell is a service), then call `set_put` for each Settings row and `acct_add` for the first-time account.
The call surface above is what to link against; the loader cannot call it until it runs on this kernel.
