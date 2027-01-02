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
under another number). Realtek does not publish the chip's documentation, so the order of the start and the values of the settings
come from OpenBSD's driver (`if_rge.c` 1.53 and `if_rgereg.h` 1.24 by Kevin Lo, ISC licence): out of the firmware's management
mode, reset, the address, Realtek's settings for the cable side, the chip settings, the rings, then sender and receiver on, all
speeds offered up to 2.5 Gbit. Polled, one frame sent at a time, like the other adapters, and like them it is one source for the
kernel's own tests and for the network service (`svc/SVCS`): in the NeOS image it runs outside the kernel, and a fault in it
restarts the service, not the PC. Left out: interrupts, link power saving (ASPM, switched off), jumbo frames, checksum and VLAN
offload, and every other chip of the family (an RTL8125A is refused with step 6).

**Licence.** Up to 0.17.0 this driver followed Linux's `r8169`, which is under the GPL. Since 0.18.0 it is written again from
OpenBSD's driver, whose ISC licence goes together with the MIT licence. ISC asks for one thing: **its copyright and permission
notice has to stay** in the source file, and with a disc that is handed on. It is a rewrite from another source, not a clean-room
one: the same author had read Linux's driver before. The older version stays in the history of the repository.

**The one known difference from OpenBSD** is Realtek's microcode: two patches (for the chip's small processor and for the cable
side) in files with a licence of their own. NeOS does not carry them. OpenBSD does not start the chip without them; Linux does
without the cable side's patch and says so in its log.

**What is tested, and what is not.** QEMU has no RTL8125 and no RTL8168. `tests/qemu-rtl8125/rtl8125.c` is a stand-in for
QEMU 8.2 written for this driver (`tests/qemu-rtl8125/build.sh <qemu source>` builds a QEMU with it). It is strict: nothing
goes out or comes in until the driver has left the management mode, powered the cable side, opened the receive gate, chosen the
32-byte descriptors in both directions and unlocked the configuration registers before writing them, and it counts what a driver
got wrong. It is under the MIT licence. With
`NEOS_QEMU_8125=<that qemu>`:

- `tests/test_net.py rtl8125`: everything the other adapters pass (DHCP, ARP, ping, IPv6, UDP, DNS, 4 KiB over TCP), the chip
  behind a PCI bridge, no complaint from the stand-in. Taking any of four start steps out of the driver makes it fail (tried by hand: each
  descriptor layout, the receive gate, the firmware's mode), and so does a short message to UDP port 319 without the padding the
  chip needs.
- `tests/test_services.py rtl8125`: the same as a service outside the kernel, with the service crashed and ended twice and the
  driver starting the chip again each time.
- `tests/test_realpc.py`: the whole system on the PC-like machine leases an address through it, and the start-up log shows the
  driver's own line (version, address, link, the address the router gave).

The stand-in was written from the same source as the driver. It proves the driver does what was meant: the registers,
their order, the rings, the frames. **It cannot prove the real chip agrees with that list.** Not known until it runs on the PC:
whether BAR 2 is where the registers are on this board, whether the chip leaves the firmware's mode and resets as expected,
whether the link comes up without Realtek's microcode, and whether frames flow. The start-up log's line is made for that
first run: it names the step when the start fails.

## TLS 1.3 client (T1-T3), all in P-Type: `sha.p curve25519.p aead.p ed25519.p rng.p tls.p x509.p`

## TLS 1.3 client and HTTPS (T1-T11), all in P-Type

`sha.p curve25519.p aead.p ed25519.p rng.p aes.p gcm.p bn.p pk.p x509.p tlsio.p tls.p https.p`, and `boot/web.p boot/webtext.p` in the NeOS image.

- **Suites** `TLS_CHACHA20_POLY1305_SHA256` and `TLS_AES_128_GCM_SHA256` (the one every TLS 1.3 server must offer), key exchange X25519.
- **The server's signature** in the handshake: RSA-PSS, ECDSA on P-256 or P-384, or Ed25519, and it must fit the kind of key in the
  certificate. `kernel/pk.p` checks signatures only (NeOS makes none of these), on numbers of up to 4096 bits from `kernel/bn.p`.
- **Certificate chains** (`kernel/x509.p`): up to eight certificates in any order, unneeded ones ignored. Each must be within its
  dates by the PC's clock, every one above the first must be a CA whose key usage allows signing certificates, a certificate with a
  critical extension NeOS does not understand is refused, the first must name the host in its subjectAltName (one leading wildcard
  label) and, if it lists uses, be for servers. Signatures: RSA PKCS #1 v1.5 (2048 to 4096 bits) and ECDSA P-256/P-384 with
  SHA-256, SHA-384 or SHA-512, and Ed25519.
- **Roots.** NeOS carries Mozilla's list of roots trusted for websites, 117 of them, as the Python package certifi 2026.10.19 ships
  it (`kernel/roots.pem`; `kernel/gen_roots.py` keeps each root's name, key and last day). To renew it, replace the file and build.
  One root uses P-521, which NeOS does not read, so 116 can end a chain. `x509_add_root` takes one more at run time (a network's own
  authority, and the tests), `x509_add_spki` trusts one key by the SHA-256 of its SubjectPublicKeyInfo, `tls_set_pin` pins an
  Ed25519 key.
- **TLS 1.2 for servers that have no 1.3** (RFC 5246). NeOS offers 1.3 first and takes 1.2 only when the server has nothing newer;
  a server that has 1.3 and answers 1.2 leaves a mark in its random, and NeOS then refuses (a downgrade by someone in between).
  Only two suites: `ECDHE-RSA-CHACHA20-POLY1305` and `ECDHE-RSA-AES128-GCM-SHA256`, the key exchange on X25519, so every session
  has forward secrecy. The certificate's RSA key signs the exchange (PSS or PKCS #1 with SHA-256, 384 or 512). The extended
  master secret (RFC 7627) is used where the server has it. No CBC, no RSA key exchange, no compression, no renegotiation, no
  resumption. A server that asks for a certificate of ours is told there is none. `tests/test_https.py` holds twelve sessions with
  such servers: five that must work and seven that must be refused.
- **API**: `tls_connect sock host hostlen`, `tls_send`, `tls_recv`, `tls_close`; `https_get host hn port path pn dst` fetches one page
  and returns the HTTP status, `https_info` says how far it got when there is none. TLS reaches the network through nine calls
  (`kernel/tlsio.p`: the stack in the same image; `boot/tlsio.p`: the network service).
- **In NeOS: `fetch` in the Terminal.** `fetch www.wikipedia.org` (or `fetch https://name:port/page`) asks; the network thread fetches
  the page through the network service and checks the certificate; `fetch` again shows what came of it: the status and the start of
  the page's text (tags, scripts and styles taken out, a body sent in chunks made whole). Only https: a plain http address is
  refused. This was the first way a person could reach the web from NeOS.
- **In NeOS: the Browser.** A program outside the kernel with one right, to ask for pages ([BROWSER.md](BROWSER.md)). It asks the
  desktop for an https address; the same network thread fetches it (`webp_round`, up to 8 MiB with headers) and the program reads
  the answer, follows a site that sends it on, makes chunks whole, lays the page out and draws it. `tests/test_browser.py` runs it
  in the booted system against servers of its own: one whose certificate a test authority signed, and one nobody vouches for.
- **Tests.** `tests/test_tls.py`: the hashes, ChaCha20-Poly1305, X25519 and Ed25519 against Python and OpenSSL, sessions with a pinned
  key and Ed25519 chains. `tests/test_https.py` feeds the kernel 489 signature cases (NIST's published ECDSA and RSA cases, right and
  wrong; RSA-PSS, AES-GCM and malformed keys and signatures made with Python's cryptography), the own signature of each of the 113
  roots that sign themselves with SHA-256 or better, 62 chains that must pass or be refused (expired, another host, not a CA, changed,
  unknown root, a circle, too long ...), 12 page answers, and 15 connections to `openssl s_server` with RSA, P-256 and P-384
  certificates. `tests/test_os_fetch.py` types `fetch` in the booted NeOS. `tests/test_https_live.py` is roadmap step 4.4's check on
  the real internet: at least five well-known sites fetched, a site asked for under another's name refused, and every site refused
  with the clock set to 2045 or 2012. It needs a direct way out, which CI has.
- **Limits.** Constant-time behaviour has not been audited; nothing here handles a secret except the session keys, and AES looks its
  S-box up by key-dependent bytes. The random number generator is a SHA-256 chain seeded from the processor's random source (RDRAND)
  where it has one, timing jitter, the MAC and the tick counter. Without RDRAND, under a virtual machine, that is weak entropy.
  One connection at a time; it is kept for the next request to the same server for 10 seconds (`tests/test_keep.py`).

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

- **TLS beyond ordinary sites.** TLS 1.2 only in its sound part (below), so a 1.2 server with an ECDSA certificate, or with only
  CBC ciphers or the RSA key exchange, cannot be reached. No AES-256 suite, no key exchange on
  P-256 (a server that insists on either refuses the connection before any certificate is seen). No revocation check (CRL, OCSP),
  no name constraints (a certificate that marks them critical is refused whole), no path length limits, no certificate
  transparency, no IP addresses or international names in certificates, no session resumption, no client certificates. HTTP is
  one GET: no redirects followed, no compression, no HTTP/2.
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
