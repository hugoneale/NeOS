#!/usr/bin/env python3
"""Generates boot/texts.p: core P-Type has no string literals yet (see docs/PTYPE-NEEDS.md), so every
string is packed into st64 stores here. Also emits the SHA-256 constants and the PS/2 scancode maps."""
import sys
EXTRA = '•·↑↓—…▶✓○●→»×÷−←'
T = [
 ('T_NESECURE','NeSecure'),('T_TYPEPW','Unlock this computer'),('T_SETPW','Set the drive password'),
 ('T_SETSUB','NeSecure asks for it every time this computer starts.'),('T_CONFIRM','Type it again'),
 ('T_CONFSUB','To be sure it is the one you meant.'),('T_LOCKSUB','This drive is encrypted. Nothing loads until it is unlocked.'),
 ('T_MIN','Use at least 8 characters.'),('T_MISMATCH','Passwords do not match. Start again.'),('T_WRONG','Wrong password. Try again.'),('T_LAST','Wrong password. One more and this drive is erased.'),
 ('T_RKSUB','Forgot the password? Type your recovery key.'),('T_RKNEW','The recovery key opened the drive. Choose a new password.'),
 ('T_RKTYPO','There is a mistake in that recovery key. Check each letter.'),('T_NOSAVE','The drive did not save it. Try again.'),
 ('T_TPMNO','The start of this PC was changed. Type the recovery key.'),
 ('T_ERASED','Too many wrong passwords: this drive was erased.'),
 ('T_PQ','Your keys never leave the memory of this computer.'),('T_ENCRYPTING','Encrypting drive'),
 ('T_ENCSUB','Every sector is sealed before anything loads.'),('T_STRETCH','Deriving keys (Argon2id, 64 MB)'),
 ('T_UNLOCKING','Unlocking…'),('T_SECURING','Securing your drive…'),
 ('T_BTN_UNLOCK','Unlock'),('T_BTN_CONT','Continue'),('T_BTN_SET','Set password'),
 ('T_BAR_SEC_L','NeSecure'),('T_BAR_SEC_R','ChaCha20-256   •   Argon2id'),
 ('T_HINT_PW','Enter  Continue      Backspace  Delete'),
 ('T_BAR_BOOT_L','NeBoot 0.17.0'),('T_BAR_BOOT_R','Kernel in P-Type, x86-64   •   Drive unlocked'),
 ('T_WORD','NeOS'),('T_TAG1','Choose how to start'),('T_TAG2','NeOS starts by itself unless you press a key'),
 ('T_O_NEOS','NeOS'),('T_O_NEOS2','The full desktop'),('T_O_NEOS3','The full desktop. Starts by itself in '),
 ('T_O_BED','NeOS Bedrock'),('T_O_BED2','Read-only recovery: agents check the drive and explain what they find'),
 ('T_O_TERM','NeOS Terminal'),('T_O_TERM2','A keyboard-only shell in tiles, without the desktop'),
 ('T_O_EXIT','Power off'),('T_O_EXIT2','Turn this computer off'),
 ('T_PILL','↑ ↓  Move      Enter  Start      F8  Bedrock      Esc  Lock'),
 ('T_STARTING','Starting NeOS'),('T_LOADING','Loading kernel and services…'),
 ('T_BEDBAR_L','NeOS Bedrock'),('T_BEDBAR_R','Signed image verified   •   Drive is read-only'),
 ('T_BEDWIN','Drive check-up'),('T_BEDWIN2','Four agents look at the drive. They only read, nothing is changed.'),
 ('T_TRACE','What they found'),('T_BTN_LOAD','Start NeOS'),('T_BTN_STAY','Check again'),
 ('T_BTN_BACK','Put my files back'),('T_BTN_BACKOFF','Leave my files'),('T_ASKBACK','Start NeOS and put your files back?'),
 ('T_BACKBODY','Files changed or deleted since the last snapshot go back to how they were.'),
 ('T_TR13','[bedrock] files go back to the snapshot when NeOS starts'),
 ('T_ASKLOAD','Start NeOS normally?'),('T_HEALTHY','NeOS is healthy. Nothing was changed.'),
 ('T_NEEDREP','A repair is needed. Nothing was written.'),
 ('T_Q_IDLE','Asleep'),('T_Q_RUN','Reading the drive header and crash reports…'),('T_Q_OK','Header is valid, no crash reports'),
 ('T_G_RUN','Opening sample sectors across the drive…'),('T_G_OK','64 of 64 sample sectors are intact'),('T_G_BAD','Some sectors did not check out'),
 ('T_W_WAIT','Waiting for Gremlin'),('T_W_OK','No repair needed'),('T_W_BAD','A repair plan is ready for you'),
 ('T_H_RUN','Writing the summary…'),('T_H_OK','Summary is ready'),
 ('T_TR1','[bedrock] signed image verified · sha-256 ok'),('T_TR2','[bedrock] main volume mounted read-only'),
 ('T_TR3','[quack] woke · crash bundle: none'),('T_TR4','[quack] nesecure header ok · 4096 sectors sealed'),
 ('T_TR5','[gremlin] sample decrypt 64/64 ok'),('T_TR6','[wrench] no change set proposed'),('T_TR7','[herald] summary ready · asking the owner once'),
 ('T_TR8','[bedrock] write blocked: read-only partition'),('T_TR9','[gremlin] verification failed'),
 ('T_BEDBAR_R2','Signed image verified   •   Started from the spare system'),
 ('T_BEDREP','System repair'),('T_BEDREP2','NeOS started from its spare copy. The system that failed is put back from it. Your files are only read.'),
 ('T_W_FIX','The system was put back from the spare copy'),('T_W_NOFIX','The system could not be put back'),
 ('T_REPAIRED','The system was put back from the spare copy. Your files were not changed.'),
 ('T_NOTREP','The system could not be put back. NeOS runs from its spare copy.'),
 ('T_TR10','[wrench] system put back from the spare copy'),('T_TR11','[wrench] could not put the system back'),
 ('T_TR12','[bedrock] started from the spare system slot'),
 ('T_TASK','← →  Choose      Enter  Press      Esc  Start menu'),('T_READONLY','Read-only'),
 ('T_TERMT','NeOS Terminal'),('T_TERMR','F2  New shell      F3  Files      F4  Close      Tab  Next      Esc  Start menu'),('T_PROMPT','» '),('T_T1','NeOS Terminal 0.17.0'),
 ('T_T2','type help for commands'),('T_THELP','help  ver  drive  files  split  close  clear  lock  menu  reboot  poweroff'),
 ('T_VER','NeBoot 0.17.0 · NeSecure 0.17.0 · P-Type kernel'),('T_DRIVE1','volume 2 MiB · 4096 sectors'),
 ('T_DRIVE2','cipher ChaCha20-256 · kdf Argon2id, 64 MB x 3'),('T_DRIVE3','state encrypted · unlocked'),
 ('T_UNKNOWN','unknown command'),('T_POWEROFF','Shutting down…'),('T_REBOOT','Restarting…'),('T_BYE','See you soon.'),
 ('T_NODISK','No NeOS drive found'),('T_NODISK2','Attach the NeOS drive and restart.'),('T_BADASSET','Boot assets failed verification'),
 ('T_BADASSET2','The boot area was changed. NeBoot refuses to use it.'),('T_SECONDS','s)'),
 ('T_SHELLT','neosh'),('T_FILEST','files'),('T_FHDR_N','Name'),('T_FHDR_S','Size'),('T_FHDR_K','Kind'),
 ('T_FROOT','NeOS disk'),('T_FBOOT','boot'),('T_FBED','bedrock'),('T_FNEOS','neos'),('T_FHDR','nesecure.hdr'),
 ('T_FNEBOOT','neboot.bin'),('T_FASSETS','assets.pak'),('T_FMANI','manifest.bin'),('T_FQ','quack.resp'),('T_FG','gremlin.resp'),
 ('T_FW','wrench.resp'),('T_FC','crier.resp'),('T_FVOL','volume.img'),('T_KDIR','Folder'),('T_KFILE','File'),
 ('T_KRO','Read-only'),('T_KENC','Encrypted · unlocked'),('T_KKERN','Boot image'),('T_DASH','—'),('T_SLASH',' / '),
 ('T_FHINT','↑ ↓  Select      Enter  Open      Backspace  Up'),('T_TILEFULL','four tiles is the limit'),
 ('T_Q','Quack'),('T_G','Gremlin'),('T_W','Wrench'),('T_H','Town Crier'),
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
norm[0x56] = '\\'; shift[0x56] = '|'          # the key right of the left Shift, which American keyboards do not have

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
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import keys
o += keys.emit()
open(sys.argv[1] if len(sys.argv) > 1 else 'texts.p', 'w').write('\n'.join(o) + '\n')
