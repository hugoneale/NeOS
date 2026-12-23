# Other devices with NeOS

Several machines that run NeOS can be paired. Each then shows how the others are doing, and they can send each other text and a look, and ask
each other's agents. `apps/link.p` is what the Devices panel and the Terminal use, `boot/link.p` the network side.

## Using it

On the first device `devices show`, on the second `devices find`, then `devices pair 1`. Both show six digits. When they are the same, say
`devices yes` on both. `devices` lists the paired ones, `devices send 1 hello` sends a text, `devices look 1` offers this device's look, and
`devices take` on the other side tries it for 20 seconds. `devices allow 1` lets that device ask the agents here: a text such as
`@quack what broke` runs Quack on the device that receives it and sends the report back. What was said is in `/home/neo/Devices/<name>.txt`.

It works through a router and with nothing but a cable: without a lease NeOS takes an address of its own (169.254.x.y, RFC 3927).

## What is safe about it

- **Closed at first.** Port 5870 is closed until the user makes the device visible (two minutes) or has a paired device.
- **The digits.** Each side sends a new key and a random number, and the asking side has to commit to its own before it sees the other's.
  Somebody in the middle therefore gets the same digits on both screens in one try out of a million, and every try needs a user.
- **Nothing is kept before both have said yes.** Then each keeps the other's public key, in `/devices` on the sealed drive.
- **Every connection has new keys** (X25519 three ways, HMAC-SHA256, ChaCha20-Poly1305). A key that is stolen later does not open what was
  sent before. A changed or repeated message ends the connection.
- **A device never does what another one says.** A text is a text. A look goes through the same checks as any other and is tried, with a way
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

Tests: `tests/test_devices.py`. It pairs with a second implementation written in Python (`tests/devices_peer.py`), which also cheats, and pairs two
virtual machines on one cable.
