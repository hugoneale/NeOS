# Other devices with NeOS

Several machines that run NeOS can be paired. Each then shows how the others are doing, and they can send each other text and a look, and ask
each other's agents. Two that are paired can share a folder and their settings, which are merged after the two have worked apart, and a
device that is lost can be revoked. `apps/link.p` is what the Devices panel and the Terminal use, `boot/link.p` the network side,
`shell/hive.p` the sharing.

## Using it

On the first device `devices show`, on the second `devices find`, then `devices pair 1`. Both show six digits. When they are the same, say
`devices yes` on both. `devices` lists the paired ones, `devices send 1 hello` sends a text, `devices look 1` offers this device's look, and
`devices take` on the other side tries it for 20 seconds. `devices allow 1` lets that device ask the agents here: a text such as
`@quack what broke` runs Quack on the device that receives it and sends the report back. What was said is in `/home/neo/Devices/<name>.txt`.

It works through a router and with nothing but a cable: without a lease NeOS takes an address of its own (169.254.x.y, RFC 3927).

## Sharing files and settings

`devices share 1` on both devices, or the switch "Share files and settings" on the device's page in the Devices panel. Nothing moves
until both have said so. From then on the two have the same folder `/home/neo/Shared`, with its subfolders, and the same choice for
these settings: light or dark and whether the clock decides, theme, accent, contrast, big text, less motion, night light, 24 hours,
notifications, lock after, VEGA, usage figures. Brightness, sound, the screen's size, how the panels were left and what follows wrong
passwords stay each device's own. `devices` and the panel say how far it is: waits for the other device, exchanging, in step.

**After working apart.** Each device notes for every shared file what is in it, when it changed and on which device, and the
versions it came from. When the two meet again they compare:

| On one device | On the other | What both have afterwards |
|---|---|---|
| changed | not touched | the changed file |
| new | nothing | the new file |
| deleted | not touched | no file; it lies in the Recycle bin of the device that took the deletion over |
| changed | changed differently | both: the later one under the name, the other beside it as `name (other xxxx).ext` |
| deleted | changed | the changed file |
| a setting changed | the same setting changed | the later choice |
| a setting changed | another setting changed | both choices |

Nothing a person wrote is thrown away by the merge. "Later" is by the clock, pushed past every time stamp the device has seen, so a
clock that runs behind cannot make a new change look old. A setting nobody has changed since sharing began is left as it is on each
device: turning sharing on does not make one device overwrite the other. A look on trial is not a choice yet and is not shared until
it is kept.

**Limits.** 256 files, each up to 2 MiB and at most 127 letters of path below `Shared`; larger ones stay where they are and
`devices` says so. Empty folders are not carried. About 60 KiB cross in each exchange and there is one or two of those a second,
so this is for documents, not for films. A file is put in place only when all of it has arrived and is what was promised.
More than six versions of one file passed on while a device was away can make that device keep its own old version beside the new one.
**A full drive.** The list of what is shared is kept on the sealed drive as two copies, `/etc/hive.a` and `/etc/hive.b`, written
in turn, each over itself. Writing over a file takes no new blocks, so a drive that has filled up since still takes every change
to the list; when the list has to grow it may use the room NeFS keeps back for the system's own files ([STORAGE.md](STORAGE.md)).
A copy cut short by a power cut is found by its sum and the other one is used. Should neither take the change, the bell says that
changes could not be saved and `devices` says which. A deletion taken over from another device normally moves the file to the
Recycle bin; with no room on the drive for that second place, the file is removed for good, because a file left where it was
would be taken for a new one at the next start and come back on every device. The shared files themselves are ordinary files:
one that does not fit on a full drive is not saved, as the bell says.

## Revoking a device

`devices revoke 1`, or "Revoke" on the device's page, for a device that is lost, stolen or given away. This device forgets it at
once: its key is deleted, it gets no answer any more, and it is put on a list of revoked devices. Every device this one shares with
takes the list over when it next hears from this one, and forgets the revoked device too, so one revocation is enough for all of
them. The list is kept on the drive.

What it cannot do: files the lost device already has stay on it, behind its drive password; NeOS does not reach into a device and
delete. A device of yours that does not share with the revoking one, or has been off since, still knows the lost device until it
hears of the revocation. A revoked device that turns up again is paired again in the usual way, by comparing the digits, and that
choice travels to the other devices like the revocation did.

## What is safe about it

- **Closed at first.** Port 5870 is closed until the user makes the device visible (two minutes) or has a paired device.
- **The digits.** Each side sends a new key and a random number, and the asking side has to commit to its own before it sees the other's.
  Somebody in the middle therefore gets the same digits on both screens in one try out of a million, and every try needs a user.
- **Nothing is kept before both have said yes.** Then each keeps the other's public key, in `/devices` on the sealed drive.
- **Every connection has new keys** (X25519 three ways, HMAC-SHA256, ChaCha20-Poly1305). A key that is stolen later does not open what was
  sent before. A changed or repeated message ends the connection.
- **A device never does what another one says.** What a sharing device offers is checked before it is taken: a path has to stay
  inside `Shared` in names this system can hold, a setting has to be a value this system knows, and contents have to give the
  number their entry promised. A device that is paired but not shared with is told nothing about the folder. A text is a text. A look goes through the same checks as any other and is tried, with a way
  back. Agents answer only where the user allowed that device, and what they want to change still needs the yes of the user in front of it.
- **Searching gives little away.** A visible device tells everybody on the network its name. Paired devices find each other with numbers that only
  they can recognise; an observer sees that a machine with NeOS is there, not which one.

What it does not do: it does not reach beyond the local network, it does not wake a sleeping device, and it was only tested with virtual
machines. The random numbers are as good as `kernel/rng.p`: on a processor without a random source of its own they come from timing alone.

## For panels

All in `apps/link.p`. `dv_ready()` is 0 in the simulator and before the drive is open: say so instead of showing an empty list.

| Call | What it gives or does |
|---|---|
| `dv_changes()` | a number that moves with every change here: redraw when it does |
| `dv_me(dst)`, `dv_rename(s)` | this device's name |
| `dv_show()`, `dv_look()`, `dv_stop()` | be visible, search, stop either |
| `dv_state()`, `dv_left()` | `DV_IDLE`, `DV_SHOWN`, `DV_LOOKING`, `DV_COMPARE`, `DV_WAITING`, `DV_PAIRED`, `DV_FAILED`, and the seconds left |
| `dv_found()`, `dv_found_name(i, dst)`, `dv_pair(i)` | the visible devices while searching |
| `dv_code()`, `dv_answer(yes)` | the digits while the state is `DV_COMPARE`; always show six, with zeros in front |
| `dv_why()` | after `DV_FAILED`: 1 no answer, 2 the other side stopped, 3 the check failed, 4 no room, 5 time up. Texts `AT_DV_W1` and on |
| `dv_count()`, `dv_at(i)` | paired devices; `dv_at` gives the row `r` that the calls below take |
| `dv_name(r, dst)`, `dv_get(r, what)` | `DV_ONLINE`, `DV_LOAD`, `DV_RAM`, `DV_RAMUSED`, `DV_UP`, `DV_PAUSED`, `DV_ALLOWED` |
| `dv_send(r, s)`, `dv_file(r, make)` | send text; the conversation's file, written like a chat |
| `dv_send_look(r)`, `dv_offer()`, `dv_take(yes)` | offer the look; the row + 1 whose look waits here; try or refuse it |
| `dv_allow(r, on)`, `dv_forget(r)` | let it ask the agents here; forget it |
| `dv_share(r, on)`, `dv_get(r, DV_SHARED)`, `dv_share_state(r)` | share with it; `SHR_ST_WAIT`, `SHR_ST_WORK`, `SHR_ST_SAME` |
| `dv_shared(k)` | 1 files shared, 2 still to come, 3 other versions kept, 4 what is in the way (`SHR_P_` bits) |
| `dv_revoke(r)` | revoke it, here and on the devices this one shares with |

## What goes over the wire for sharing

Inside the connection two paired devices already make (new keys each time, ChaCha20-Poly1305 frames), sharing adds frames of kind 4,
one record each, sent only to a device this one shares with. A record starts with its type in 8 bytes:

| Type | Record | Then |
|---|---|---|
| 1 | how things are: a sum over all entries, settings and revoked devices (16 bytes), then value and stamp of each setting | two devices with the same sum send nothing more |
| 2 | the revoked devices: key and a count each, odd when revoked, even when paired again since | the higher count is taken |
| 3 | one entry: deleted or not, stamp, size, the contents' number, the six versions before, path | sent as a list when the sums differ |
| 5 | "send me these contents from this byte on" | answered with type 6 |
| 6 | up to 1000 bytes of contents | written beside the folder until all are there |

The contents' number is 128 bits worked out from the bytes (`shr_hash`). It is not a cryptographic hash: it tells versions apart
and finds a damaged transfer between a person's own devices, and it is the connection's encryption, not this number, that keeps
others out.

Tests: `tests/test_sharing.py`: two virtual machines on one cable that are changed while the cable is out, restarted, and one of them
revoked; a second implementation in Python that offers files, sends paths and contents that must be refused, and revokes; and a
drive filled to the last block, on which a deletion is taken over, the machine is switched off, and the file has not come back.
`tests/test_devices.py`. It pairs with a second implementation written in Python (`tests/devices_peer.py`), which also cheats, and pairs two
virtual machines on one cable.
