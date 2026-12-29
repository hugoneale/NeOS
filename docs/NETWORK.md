# NeOS networking (N1-N6)

**Where it runs.** In the NeOS image the adapter's driver and the stack are a service outside the kernel (`svc/net.p`,
[SERVICES.md](SERVICES.md)); the desktop asks it through `kernel/netcli.p`. The stand-alone kernel still builds the same sources
into itself for the tests below, and `tests/test_services.py` runs them as the service on the same four adapters (and the RTL8125 stand-in).

All of it is P-Type, built by the self-hosted compiler with the rest of the kernel (`kernel/PARTS`). The stack is
single-threaded and poll-driven: one thread owns it and calls `net_poll` (every blocking call does). Tests run in
QEMU, `python3 tests/test_net.py`, once per adapter.

## Layers

| file | what |
|---|---|
| `kernel/pci.p` | PCI config access (ports 0xcf8/0xcfc), scan of buses 0-7, adapter detection by vendor/device |
| `kernel/nic.p` | adapter layer: `nic_init`, `nic_send addr len`, `nic_recv` (copies one frame to `NRXB`), MAC, counters |
| `kernel/virtio.p` | virtio-net, legacy (transitional) PCI interface, split virtqueues (`-device virtio-net-pci,disable-modern=on`) |
| `kernel/e1000.p` | Intel 8254x family and 82574 (`e1000`, `e1000e` in QEMU), MMIO, 32 RX / 8 TX legacy descriptors |
| `kernel/rtl8139.p` | Realtek RTL8139, port I/O, 8 KiB receive ring, four TX slots |
| `kernel/rtl8125.p` | Realtek RTL8125 2.5 Gbit (the first real PC's own chip), memory-mapped at BAR 2, descriptor rings. **Never run on the real chip yet**, see below |
| `kernel/net.p` | Ethernet, ARP cache and requests, IPv4, ICMP echo (answer and ping), UDP sockets, checksums |
| `kernel/ip6.p` | IPv6, link-local address from the MAC, router solicitation/advertisement and SLAAC for a /64, neighbour discovery, ICMPv6 echo |
| `kernel/dhcp.p` | DHCP client (discover, offer, request, ack) and DNS resolver (A records, 8-entry cache, dotted-quad shortcut) |
| `kernel/tcp.p` | TCP: active and passive open, receive ring, stop-and-wait send with retransmission, graceful close, RST |
| `kernel/netinit.p` | `net_init`, `net_status` |

## Using it

```
k = call net_init                 ; finds and starts an adapter (0 = none)
ok = call dhcp_run                ; 1 when an address was leased (ip, mask, gateway, dns in NETS)
ip = call dns_resolve name len    ; name at a physical address; 0 on failure
s = call tcp_connect ip 80        ; -1 on failure
n = call tcp_send s data len      ; blocks until acknowledged
n = call tcp_recv s buf 4096 300  ; waits up to 300 ticks (3 s); -1 when the connection ended and nothing is left
call tcp_close s
```

UDP: `udp_open port`, `udp_send dst sport dport data len`, `udp_recv sock buf max ticks`. Ping: `net_ping dst ticks`
returns the round trip in ticks plus one, 0 on timeout. IPv6: `ip6_autoconf ticks`, `ip6_ping addr16 ticks`.

Rule for senders: call `net_prep dst` (it may poll while ARP resolves) before building a frame in `NTXB`; `ip_output`
never polls, so a frame under construction is never overwritten.

## Shell tray

`net_status` returns 0 no adapter, 1 adapter without an address, 2 address leased, 3 the gateway has answered a
ping. The shell keeps it in `G_NET` (`shell_net_set`); the top bar lights 0, 1, 3 or 4 of its four bars. The network thread
asks the service twice a second (`nc_status`) and the shell shows what it said last.

## What the tests prove (QEMU 8.2, user-mode networking, servers on the host)

For each of virtio-net, e1000, e1000e and rtl8139 (and the RTL8125 stand-in, see its own part below): PCI detection, DHCP lease (10.0.2.15), ARP for the gateway, ICMP
echo, IPv6 router advertisement + neighbour discovery + echo to the router, UDP echo (200 bytes), DNS A lookup against
a host-side server, TCP client echo of 4 KiB (retransmission and window logic exercised by the real ring), connection
to a closed port refused with RST, and (virtio run) TCP server accept through a port forward.

## Realtek RTL8125: written for a chip no emulator has

`kernel/rtl8125.p` drives the wired chip of the first real PC (10ec:8125 revision 05, an RTL8125B; 10ec:8162 is the same chip
under another number). Realtek does not publish the chip's documentation, so the start follows what Linux's `r8169` does for it
(v6.6), register by register: out of the firmware's management mode, reset, the address, Realtek's PHY settings, the chip
settings, the rings, then sender and receiver on, all speeds offered up to 2.5 Gbit. Polled, one frame sent at a time, like the
other adapters, and like them it is one source for the kernel's own tests and for the network service (`svc/SVCS`): in the NeOS
image it runs outside the kernel, and a fault in it restarts the service, not the PC. Left out: interrupts, link power saving (ASPM, switched off), jumbo frames, checksum and VLAN offload, the PHY
firmware patch `rtl8125b-2.fw` (Linux runs without it too), pause frames, the RTL8125A's own PCI Express and PHY tuning.

**What is tested, and what is not.** QEMU has no RTL8125 and no RTL8168. `tests/qemu-rtl8125/rtl8125.c` is a stand-in for
QEMU 8.2 written for this driver (`tests/qemu-rtl8125/build.sh <qemu source>` builds a QEMU with it). It is strict: nothing
goes out or comes in until the driver has left the management mode, opened the receive gate, switched to the old transmit
descriptor layout and unlocked the configuration registers before writing them, and it counts what a driver got wrong. With
`NEOS_QEMU_8125=<that qemu>`:

- `tests/test_net.py rtl8125`: everything the other adapters pass (DHCP, ARP, ping, IPv6, UDP, DNS, 4 KiB over TCP), the chip
  behind a PCI bridge, no complaint from the stand-in. Taking either of two start steps out of the driver makes it fail.
- `tests/test_services.py rtl8125`: the same as a service outside the kernel, with the service crashed and ended twice and the
  driver starting the chip again each time.
- `tests/test_realpc.py`: the whole system on the PC-like machine leases an address through it, and the start-up log shows the
  driver's own line (version, address, link, the address the router gave).

The stand-in was written from the same register list as the driver. It proves the driver does what was meant: the registers,
their order, the rings, the frames. **It cannot prove the real chip agrees with that list.** Not known until it runs on the PC:
whether BAR 2 is where the registers are on this board, whether the chip leaves the firmware's mode and resets as expected,
whether the link comes up without the PHY firmware patch, and whether frames flow. The start-up log's line is made for that
first run: it names the step when the start fails.

## TLS 1.3 client (T1-T3), all in P-Type: `sha.p curve25519.p aead.p ed25519.p rng.p tls.p x509.p`

- Suite `TLS_CHACHA20_POLY1305_SHA256`, key exchange X25519, server signatures Ed25519. SHA-256/512, HMAC, HKDF,
  X25519, ChaCha20-Poly1305 and Ed25519 verification are written here, checked against hashlib, `cryptography` and OpenSSL.
- API: `tls_connect sock host hostlen`, `tls_send`, `tls_recv`, `tls_close`. Server trust is either a **pinned key**
  (`tls_set_pin`) or a **certificate chain** (`x509_add_anchor key`, then connect): up to 4 certificates, validity dates
  against the CMOS clock, CA flag on issuers, issuer/subject linkage, each signature, and the host name against the
  subjectAltName (one leading wildcard label).
- Tests (`tests/test_tls.py`) run `openssl s_server`: pinned-key handshake and a 3.7 KB multi-record download, wrong pin
  refused, chain leaf+intermediate to root, intermediate or leaf as the anchor, unknown anchor, wrong host, expired
  certificate, a leaf not signed by the intermediate, and `*.localhost` against a bare name: all refused as they should be.
- Limits: the random number generator is a SHA-256 chain seeded from the processor's random source (RDRAND) where it has one, timing
  jitter, the MAC and the tick counter. Without RDRAND, under a virtual machine, that is weak entropy.
  Constant-time behaviour has not been audited.

## Wi-Fi station (W1-W4): `sha1.p aes.p wifi.p`

- WPA2-Personal: PBKDF2-HMAC-SHA1 passphrase to key, 802.11 probe / authenticate / associate, the EAPOL 4-way handshake
  (PTK by the PRF, MIC check, AES key unwrap of the group key), AES-CCMP with packet numbers and replay rejection.
- The radio is virtual, like Linux `mac80211_hwsim`: 802.11 frames ride inside Ethernet frames of type 0x88b5 on any
  adapter above. `nic_send`/`nic_recv` switch to the 802.11 layer once `wifi_scan` or `wifi_connect` runs, so DHCP, ARP, IP
  and TCP work unchanged over the "air".
- `tests/test_wifi.py` boots against `tests/wifi_ap.py` (a Python WPA2 access point on a QEMU socket netdev) on virtio, e1000
  and rtl8139: scan, handshake, DHCP over CCMP, ping, a replayed frame and a corrupted frame dropped; a wrong passphrase
  fails the handshake (the AP sees the bad MIC) and carries no traffic.
- Not done: real chipset drivers (firmware, DMA rings), WPA3/SAE, 802.11n+ rates, power save, roaming, group key
  rekeying, a regulatory database, hidden networks.

## Not done yet (honest list)

- **TLS public-web certificates.** The chain checker handles Ed25519 certificates only. RSA and ECDSA P-256 chains (what
  most websites present), a system root store, revocation, TLS 1.2 and other suites are not done.
- **Real Wi-Fi chipsets.** Only the virtual radio below exists.
- **Realtek 8168/8169, Wi-Fi, USB ethernet, modern-only virtio, Intel I210/I225.** The device ids are recognised
  where known, but no driver runs for them: there is no emulator for them here and a driver nobody has run would be a guess.
- **Interrupt-driven receive, DMA bounce for >4 GiB, multiple NICs, routing table, ARP expiry, IP fragmentation,
  TCP out-of-order queue, congestion control, TCP/UDP over IPv6, DHCPv6, DNS over TCP and AAAA.**
- Not thread-safe: one owner thread.

## Found while building it (for PTYPE-NEEDS)

- `len`, `rem`, `max`, `min` and the other operation names cannot be parameter or variable names (error 9, no message).
- A name keeps its type: `b = static X` then `b = addr b` is error 7. Use two names.
- `addr` needs `!hw`; a function that returns a value needs `-> i64` even when it only ends in `ret r` (error 61).
- Seven parameters are refused (error 26); `tcp_refuse` packs two of them into one word.
- `static` indexes count elements, `phys` windows are the only way to reach a device buffer; both paid off: no network
  bug in this stack was a memory error, because every access is bounds-checked.
