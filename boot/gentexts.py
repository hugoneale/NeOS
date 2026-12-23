#!/usr/bin/env python3
"""Generates boot/texts.p: core P-Type has no string literals yet (see docs/PTYPE-NEEDS.md), so every
string is packed into st64 stores here. Also emits the SHA-256 constants and the PS/2 scancode maps."""
import sys
EXTRA = '•·↑↓—…▶✓○●→»×÷−←'
T = [
 ('T_NESECURE','NeSecure'),('T_TYPEPW','Type Password to Access'),('T_SETPW','Set a Secure Password'),
 ('T_SETSUB','Can be changed from inside NeOS, but not from outside.'),('T_CONFIRM','Confirm Password'),
 ('T_CONFSUB','Type the same password again.'),('T_LOCKSUB','This drive is encrypted. Nothing loads until it is unlocked.'),
 ('T_MIN','Use at least 8 characters.'),('T_MISMATCH','Passwords do not match. Start again.'),('T_WRONG','Wrong password. Try again.'),('T_LAST','Wrong password. One more and this drive is erased.'),('T_RKSUB','Forgot the password? Type your recovery key.'),('T_RKNEW','The recovery key opened the drive. Choose a new password.'),
 ('T_RKTYPO','There is a mistake in that recovery key. Check each letter.'),('T_NOSAVE','The drive did not save it. Try again.'),
 ('T_ERASED','Too many wrong passwords: this drive was erased.'),
 ('T_PQ','ChaCha20-256 · Argon2id password hashing · keys never leave memory'),('T_ENCRYPTING','Encrypting drive'),
 ('T_ENCSUB','Every sector is sealed before anything loads.'),('T_STRETCH','Deriving keys (Argon2id, 64 MB)'),
 ('T_UNLOCKING','Unlocking…'),('T_SECURING','Securing your drive…'),
 ('T_BTN_UNLOCK','Unlock'),('T_BTN_CONT','Continue'),('T_BTN_SET','Set Password'),
 ('T_BAR_SEC_L','NeSecure · pre-boot'),('T_BAR_SEC_R','POST-QUANTUM  •  CHACHA20-256  •  ARGON2ID'),
 ('T_HINT_PW','Enter : Continue   |   Backspace : Delete'),
 ('T_BAR_BOOT_L','NeOS BOOT MANAGER v0.2.0'),('T_BAR_BOOT_R','KERNEL: P-TYPE X86_64   |   FIRMWARE: BIOS   |   DRIVE: UNLOCKED'),
 ('T_WORD','NeOS'),('T_TAG1','AI-First Kernel • Built in P-Type'),('T_TAG2','Cross-Computer OS & Sub-Agent Architecture'),
 ('T_O_NEOS','NeOS'),('T_O_NEOS2','Default — loads the full operating system'),('T_O_NEOS3','Default — loads the full operating system (auto-booting in '),
 ('T_O_BED','NeOS Bedrock'),('T_O_BED2','Safe Mode — read-only recovery shell with repair agents'),
 ('T_O_TERM','NeOS Terminal'),('T_O_TERM2','Loads a terminal-first, no-GUI version of the OS'),
 ('T_O_EXIT','Exit / Shutdown'),('T_O_EXIT2','Power off the system'),
 ('T_MENU_HINT','Press [↑ / ↓] to navigate   •   [Enter] to boot   •   any key stops the countdown'),
 ('T_PILL','↑↓ : Navigate   |   Enter : Select   |   Esc : Back   |   F8 : Bedrock'),
 ('T_STARTING','Starting NeOS'),('T_LOADING','Loading kernel and services…'),
 ('T_BEDBAR_L','BEDROCK · read-only twin'),('T_BEDBAR_R','READ-ONLY   •   SIGNED IMAGE VERIFIED   •   RESPONDERS AWAKE'),
 ('T_BEDWIN','Bedrock Repair'),('T_BEDWIN2','Cold-storage responders checking NeOS. The main volume is mounted read-only.'),
 ('T_TRACE','Smart Trace'),('T_BTN_LOAD','Load into Normal OS'),('T_BTN_STAY','Stay in Bedrock'),
 ('T_ASKLOAD','Do you want to load into Normal OS operations?'),('T_HEALTHY','NeOS is healthy. Nothing was changed.'),
 ('T_NEEDREP','A repair is needed. Nothing was written; roll-back is offered after review.'),
 ('T_Q_IDLE','asleep in cold storage'),('T_Q_RUN','reading the NeSecure header and crash bundle…'),('T_Q_OK','header valid · no crash bundle · 0 panics'),
 ('T_G_RUN','decrypting sample sectors across the volume…'),('T_G_OK','64 of 64 sample sectors verified'),('T_G_BAD','some sectors failed to verify'),
 ('T_W_WAIT','queued behind Gremlin\'s verdict'),('T_W_OK','no repair needed · nothing written'),('T_W_BAD','repair plan drafted · waiting for you'),
 ('T_H_RUN','writing the summary…'),('T_H_OK','summary ready'),
 ('T_TR1','[bedrock] signed image verified · sha-256 ok'),('T_TR2','[bedrock] main volume mounted read-only'),
 ('T_TR3','[quack] woke · crash bundle: none'),('T_TR4','[quack] nesecure header ok · 4096 sectors sealed'),
 ('T_TR5','[gremlin] sample decrypt 64/64 ok'),('T_TR6','[wrench] no change set proposed'),('T_TR7','[herald] summary ready · asking the owner once'),
 ('T_TR8','[bedrock] write blocked: read-only partition'),('T_TR9','[gremlin] verification failed'),
 ('T_TASK','Bedrock'),('T_READONLY','READ-ONLY'),
 ('T_TERMT','neosh'),('T_TERMR','F2 split  ·  F3 files  ·  F4 close  ·  Tab focus  ·  Esc menu'),('T_PROMPT','» '),('T_T1','NeOS terminal 0.3 · tiled, keyboard first'),
 ('T_T2','type help for commands'),('T_THELP','help  ver  drive  files  split  close  clear  lock  menu  reboot  poweroff'),
 ('T_VER','NeoBoot 0.2 · NeSecure 0.2 · P-Type kernel'),('T_DRIVE1','volume 2 MiB · 4096 sectors'),
 ('T_DRIVE2','cipher ChaCha20-256 · kdf Argon2id, 64 MB x 3'),('T_DRIVE3','state encrypted · unlocked'),
 ('T_UNKNOWN','unknown command'),('T_POWEROFF','Shutting down…'),('T_REBOOT','Restarting…'),('T_BYE','See you soon.'),
 ('T_NODISK','No NeOS drive found'),('T_NODISK2','Attach the NeOS drive and restart.'),('T_BADASSET','Boot assets failed verification'),
 ('T_BADASSET2','The boot area was changed. NeoBoot refuses to use it.'),('T_SECONDS','s)'),
 ('T_OFFLINE','Offline'),('T_AC','AC'),('T_WS1','1'),('T_WS2','2'),('T_WS3','3'),
 ('T_SHELLT','neosh'),('T_FILEST','files'),('T_FHDR_N','Name'),('T_FHDR_S','Size'),('T_FHDR_K','Kind'),
 ('T_FROOT','NeOS disk'),('T_FBOOT','boot'),('T_FBED','bedrock'),('T_FNEOS','neos'),('T_FHDR','nesecure.hdr'),
 ('T_FNEBOOT','neboot.bin'),('T_FASSETS','assets.pak'),('T_FMANI','manifest.bin'),('T_FQ','quack.resp'),('T_FG','gremlin.resp'),
 ('T_FW','wrench.resp'),('T_FC','crier.resp'),('T_FVOL','volume.img'),('T_KDIR','Folder'),('T_KFILE','File'),
 ('T_KRO','Read-only'),('T_KENC','Encrypted · unlocked'),('T_KKERN','Boot image'),('T_DASH','—'),('T_SLASH',' / '),
 ('T_FHINT','↑↓ select  ·  Enter open  ·  Backspace up'),('T_TILEFULL','four tiles is the limit'),
 ('T_Q','Quack · DEBUGGER'),('T_G','Gremlin · TESTER'),('T_W','Wrench · DEVOPS'),('T_H','Town Crier · HERALD'),
]
K = [0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2]
H0 = [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19]
# scancode set 1 (QEMU i8042 translation), US layout
rows = {0x02:'1234567890-=',0x10:'qwertyuiop[]',0x1e:"asdfghjkl;'`",0x2c:'zxcvbnm,./'}
sh = {'1':'!','2':'@','3':'#','4':'$','5':'%','6':'^','7':'&','8':'*','9':'(','0':')','-':'_','=':'+','[':'{',']':'}',';':':',"'":'"','`':'~',',':'<','.':'>','/':'?'}
norm, shift = {}, {}
for base, s in rows.items():
    for i, ch in enumerate(s):
        code = base + i
        if base == 0x1e and i >= 9: code = 0x27 + (i - 9) if i < 11 else 0x29
        norm[code] = ch
for c, ch in list(norm.items()):
    shift[c] = ch.upper() if ch.isalpha() else sh.get(ch, ch)
norm[0x39] = shift[0x39] = ' '
norm[0x2b] = '\\'; shift[0x2b] = '|'

o = ['; generated by boot/gentexts.py. Do not edit by hand.', 'static NTXT 512']
for i, (k, t) in enumerate(T): o.append('const %s %d' % (k, i))
o.append('; put text number k into NTXT, return its length')
o.append('fn ntext k:i64 -> i64')
o.append('  b = static NTXT')
o.append('  n = 0')
for k, t in T:
    assert all(ord(ch) < 127 or ch in EXTRA for ch in t), t
    d = bytes((128 + EXTRA.index(ch)) if ch in EXTRA else ord(ch) for ch in t)
    o.append("  ; '%s'" % t.encode('ascii', 'replace').decode()); o.append('  if eq k %s' % k)
    for j in range(0, len(d), 8):
        o.append('    st64 b %d 0x%x' % (j // 8, int.from_bytes(d[j:j+8], 'little')))
    o.append('    n = %d' % len(d)); o.append('  end')
o.append('  ret n'); o.append('endfn')
import os
o.append('static SHK 544')
if not os.environ.get('NEOS_NOSHA'):
    o.append('; SHA-256 round constants into ctx words 72..135')
    o.append('fn sha_k c:buf')
    for i, v in enumerate(K): o.append('  st32 c %d 0x%08x' % (72 + i, v))
    o.append('endfn')
    o.append('fn sha_h c:buf')
    for i, v in enumerate(H0): o.append('  st32 c %d 0x%08x' % (i, v))
    o.append('endfn')
o.append('static KMAP 128'); o.append('static KMAPS 128')
o.append('fn keymap_init')
o.append('  a = static KMAP'); o.append('  b = static KMAPS')
for c in sorted(norm):
    o.append('  st8 a %d %d' % (c, ord(norm[c]))); o.append('  st8 b %d %d' % (c, ord(shift[c])))
o.append('endfn')
open(sys.argv[1] if len(sys.argv) > 1 else 'texts.p', 'w').write('\n'.join(o) + '\n')
