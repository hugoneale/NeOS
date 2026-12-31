; apps/link.p: other devices that run NeOS. What the Devices panel and the Terminal's `devices` show and do; the network side is
; boot/link.p, which runs in the network thread of the full image. In the simulator nothing answers and dv_ready stays 0.
; Nothing is open on the network until this device is made visible or has a paired device. Two devices are paired when both users
; have compared the same six digits. After that they tell each other how they are, and can send text and a look. A device never runs
; anything another one sends: a look is an offer that is checked and tried like any other, and an agent answers another device only
; where its user allowed that (dv_allow).
;
; DVS words: 0 request, 1 its argument, 2 state, 3 the six digits, 4 devices found, 5 answer (1 yes, 2 no), 6 loaded, 7 paired list
; changed (to be saved), 8 why it failed, 9 seconds left, 10 changes so far (a panel redraws when it moves)
static DVS 512
const LQ_SHOW 1
const LQ_LOOK 2
const LQ_PAIR 3
const LQ_STOP 4
const LQ_FORGET 5
const DV_IDLE 0
const DV_SHOWN 1
const DV_LOOKING 2
const DV_COMPARE 3
const DV_WAITING 4
const DV_PAIRED 5
const DV_FAILED 6
; paired devices, 8 of 256 bytes. Words: 0 used, 1 address, 2 second it last answered, 3 load, 4 memory, 5 memory used, 6 seconds it
; is on, 7 agents that are paused, 8 may ask agents, 9 answers now; bytes: 96 name (32), 128 public key (32), 160 shared key (32)
static LKPE 2048
; found devices, 8 of 64 bytes: word 0 used, 1 address; bytes 16: name
static LKFO 512
; messages to send and received, 8 of 1088 bytes each. Words: 0 in use, 1 device, 2 kind (2 text, 3 look), 3 length; text from byte 32
static LKOUT 8704
static LKIN 8704
; this device: secret key, public key, name (32 bytes each), word 12 set when there is one
static LKID 128
; the look another device offers: word 0 device + 1, 1 length; text from byte 16
static LKLOOK 1048
static DVB 1100
; shared files and settings (shell/hive.p does the work, boot/link.p carries it). A batch of records for one device goes out in SHRO and
; comes in in SHRI. Words: 0 whose it is (SHRO: 0 the desktop fills it, 1 ready to go, 2 going; SHRI: 0 the network may fill it, 3 it is
; filling it, 1 ready for the desktop), 1 the device's row, 2 bytes of records. The records start at byte 64, each 2 bytes of length and
; then that many bytes
static SHRO 65600
static SHRI 65600
; SHRQ words: 0 row + 1 to revoke, 1 files that are shared, 2 files still to come, 3 other versions kept so far, 4 what stands in the
; way (SHR_P_ bits), 5 changes so far; 8 + r how far device r is (SHR_ST_); 16 + r this device has more for r; 24 + r device r said it has more
static SHRQ 512
const DV_SHARED 10
const SHR_ST_OFF 0
const SHR_ST_WAIT 1
const SHR_ST_WORK 2
const SHR_ST_SAME 3
const SHR_P_SAVE 1
const SHR_P_ROOM 2
const SHR_P_BIG 4
const SHR_P_MANY 8

; 1 when the network side runs (the full image, with the drive open)
fn dv_ready -> i64
  s = static DVS
  ret s.u64[6]
endfn

fn dv_state -> i64
  s = static DVS
  ret s.u64[2]
endfn

; the six digits to compare, while the state is DV_COMPARE
fn dv_code -> i64
  s = static DVS
  ret s.u64[3]
endfn

; why it failed: 1 no answer, 2 the other side said no or stopped, 3 the check failed, 4 no room, 5 time is up
fn dv_why -> i64
  s = static DVS
  ret s.u64[8]
endfn

fn dv_left -> i64
  s = static DVS
  ret s.u64[9]
endfn

; moves each time something here changes
fn dv_changes -> i64
  s = static DVS
  ret s.u64[10]
endfn

fn dv_bump
  s = static DVS
  s.u64[10] = s.u64[10] + 1
endfn

fn dv_ask q:i64 a:i64 -> i64
  s = static DVS
  if s.u64[6] == 0
    ret 0
  end
  s.u64[1] = a
  s.u64[5] = 0
  s.u64[0] = q
  ret 1
endfn

; let other devices see this one for two minutes / look for visible ones / pair with found device i / stop any of these
fn dv_show -> i64
  ret dv_ask(LQ_SHOW, 0)
endfn

fn dv_look -> i64
  ret dv_ask(LQ_LOOK, 0)
endfn

fn dv_pair i:i64 -> i64
  if i >= dv_found()
    ret 0
  end
  ret dv_ask(LQ_PAIR, i)
endfn

fn dv_stop -> i64
  ret dv_ask(LQ_STOP, 0)
endfn

; the digits are the same on both screens (1) or not (0)
fn dv_answer yes:i64 -> i64
  s = static DVS
  if s.u64[2] != DV_COMPARE
    ret 0
  end
  if yes != 0
    s.u64[5] = 1
  else
    s.u64[5] = 2
  end
  ret 1
endfn

fn dv_zname b:buf dst:buf -> i64
  n = 0
  while n < 31
    if b[n] == 0
      break
    end
    dst[n] = b[n]
    n += 1
  end
  ret n
endfn

fn dv_found -> i64
  s = static DVS
  ret s.u64[4]
endfn

fn dv_found_name i:i64 dst:buf -> i64
  if i >= dv_found()
    ret 0
  end
  f = static LKFO
  p = i * 64 + 16
  s = slice f p 32
  ret dv_zname(s, dst)
endfn

; this device's name
fn dv_me dst:buf -> i64
  d = static LKID
  s = slice d 64 32
  ret dv_zname(s, dst)
endfn

fn dv_rename s:buf -> i64
  n = len(s)
  if n == 0
    ret 0
  end
  if n > 24
    n = 24
  end
  for i 0 n
    if s[i] < 32
      ret 0
    end
    if s[i] > 126
      ret 0
    end
  end
  d = static LKID
  for i 0 32
    c = 0
    if i < n
      c = s[i]
    end
    d[64 + i] = c
  end
  k = static DVS
  k.u64[7] = 1
  dv_bump()
  ret 1
endfn

; paired devices. The table has holes: dv_at gives the row of the i-th one, and the calls below take that row
fn dv_count -> i64
  p = static LKPE
  n = 0
  for i 0 8
    if p.u64[i * 32] != 0
      n += 1
    end
  end
  ret n
endfn

fn dv_at i:i64 -> i64
  p = static LKPE
  n = 0
  for r 0 8
    if p.u64[r * 32] != 0
      if n == i
        ret r
      end
      n += 1
    end
  end
  ret -1
endfn

fn dv_name r:i64 dst:buf -> i64
  if r >= 8
    ret 0
  end
  if r < 0
    ret 0
  end
  p = static LKPE
  a = r * 256 + 96
  s = slice p a 32
  ret dv_zname(s, dst)
endfn

; a figure of paired device r
const DV_ONLINE 9
const DV_LOAD 3
const DV_RAM 4
const DV_RAMUSED 5
const DV_UP 6
const DV_PAUSED 7
const DV_ALLOWED 8
fn dv_get r:i64 f_:i64 -> i64
  if r >= 8
    ret 0
  end
  if r < 0
    ret 0
  end
  p = static LKPE
  ret p.u64[r * 32 + f_]
endfn

fn dv_forget r:i64 -> i64
  if dv_get(r, 0) == 0
    ret 0
  end
  ret dv_ask(LQ_FORGET, r)
endfn

; may device r ask this device's agents? No at first
fn dv_allow r:i64 on:i64 -> i64
  if dv_get(r, 0) == 0
    ret 0
  end
  p = static LKPE
  p.u64[r * 32 + DV_ALLOWED] = on
  s = static DVS
  s.u64[7] = 1
  dv_bump()
  ret 1
endfn

; share the folder Shared and the settings with device r, or stop. Both devices have to say so before anything moves
fn dv_share r:i64 on:i64 -> i64
  if dv_get(r, 0) == 0
    ret 0
  end
  p = static LKPE
  v = 0
  if on != 0
    v = 1
  end
  p.u64[r * 32 + DV_SHARED] = v
  s = static DVS
  s.u64[7] = 1
  dv_bump()
  ret 1
endfn

; device r is lost or no longer mine: it is forgotten here, and every device this one shares with forgets it too when it next hears of it
fn dv_revoke r:i64 -> i64
  if dv_get(r, 0) == 0
    ret 0
  end
  q = static SHRQ
  if q.u64[0] != 0
    ret 0
  end
  q.u64[0] = r + 1
  dv_bump()
  ret 1
endfn

; how sharing with device r stands (SHR_ST_), and the figures of SHRQ
fn dv_share_state r:i64 -> i64
  if r >= 8
    ret 0
  end
  if r < 0
    ret 0
  end
  q = static SHRQ
  ret q.u64[8 + r]
endfn

fn dv_shared k:i64 -> i64
  q = static SHRQ
  ret q.u64[k]
endfn

; put a message of kind k for device r in the queue; 0 when it is full
fn dv_put r:i64 k:i64 s:buf -> i64
  if dv_get(r, 0) == 0
    ret 0
  end
  o = static LKOUT
  n = len(s)
  if n > 1024
    n = 1024
  end
  if n == 0
    ret 0
  end
  for i 0 8
    w = i * 136
    if o.u64[w] == 0
      a = w * 8 + 32
      for j 0 n
        o[a + j] = s[j]
      end
      o.u64[w + 1] = r
      o.u64[w + 2] = k
      o.u64[w + 3] = n
      o.u64[w] = 1
      dv_bump()
      ret 1
    end
  end
  ret 0
endfn

; the conversation with device r: /home/neo/Devices/<name>.txt, written like a chat (apps/chat.p). 0 when it cannot be made
fn dv_file r:i64 make:i64 -> i64
  b = static ATB
  n = atext(AT_DV_DIR)
  s = slice b 0 9
  h = afs_resolve(1, s)
  if h == 0
    ret 0
  end
  m = n - 10
  s = slice b 10 m
  d = vfs_find(h, s)
  if d == 0
    if make == 0
      ret 0
    end
    d = vfs_make(h, s, VKIND_DIR)
    if d == 0
      ret 0
    end
  end
  q = static DVB
  n = dv_name(r, q)
  for i 0 n
    if q[i] == 47
      q[i] = 45
    end
  end
  q[n] = 46
  q[n + 1] = 116
  q[n + 2] = 120
  q[n + 3] = 116
  m = n + 4
  s = slice q 0 m
  f = vfs_find(d, s)
  if f == 0
    if make != 0
      f = vfs_make(d, s, VKIND_FILE)
    end
  end
  ret f
endfn

; send text to device r; a text that starts with "@quack " and so on asks that agent there. 1 when it is on its way
fn dv_send r:i64 s:buf -> i64
  if dv_put(r, 2, s) == 0
    ret 0
  end
  f = dv_file(r, 1)
  if f != 0
    ch_add(f, 62, s)
  end
  ret 1
endfn

; offer this device's look to device r
fn dv_send_look r:i64 -> i64
  n = lk_text()
  t = static LKT
  s = slice t 0 n
  ret dv_put(r, 3, s)
endfn

; the look a device offers: its row + 1, or 0. dv_take tries it (apps/look.p: checked, 20 seconds, then it goes back) or refuses it. 1 when it is on
fn dv_offer -> i64
  o = static LKLOOK
  ret o.u64[0]
endfn

fn dv_take yes:i64 -> i64
  o = static LKLOOK
  if o.u64[0] == 0
    ret 0
  end
  o.u64[0] = 0
  dv_bump()
  if yes == 0
    ret 0
  end
  n = o.u64[1]
  s = slice o 16 n
  lk_begin()
  if lk_read(s) != 0
    ret 0
  end
  if lk_go() != 0
    ret 0
  end
  ret 1
endfn

; which agent a text that starts with @ asks: 1 and up, or 0. DVB holds the name
fn dv_agent s:buf -> i64
  if len(s) < 3
    ret 0
  end
  if s[0] != 64
    ret 0
  end
  q = static DVB
  for w 1 ch_whos()
    m = ch_who_name(w, q)
    if m < len(s)
      same = 1
      for k 0 m
        if ch_low(q[k]) != ch_low(s[k + 1])
          same = 0
        end
      end
      if same != 0
        ret w
      end
    end
  end
  ret 0
endfn

; every shell tick: what came in goes into the conversation, a look becomes an offer, and an agent that may answer does
fn dv_tick
  q = static DVAG
  if q.u64[0] != 0
    if agx_thinking() == 0
      q.u64[0] = 0
      x = 0
      if agx_pending() != 0
        x = 1
      end
      dv_agent_tell(q.u64[1], q.u64[2], x)
    end
  end
  b = static LKIN
  for i 0 8
    w = i * 136
    if b.u64[w] != 0
      r = b.u64[w + 1]
      k = b.u64[w + 2]
      n = b.u64[w + 3]
      a = w * 8 + 32
      if n > 1024
        n = 1024
      end
      s = slice b a n
      if dv_get(r, 0) != 0
        if k == 3
          o = static LKLOOK
          for j 0 n
            o[16 + j] = s[j]
          end
          o.u64[1] = n
          o.u64[0] = r + 1
        end
        if k == 2
          f = dv_file(r, 1)
          if f != 0
            ch_add(f, 60, s)
            msg_device(r)
          end
          g = dv_agent(s)
          if g != 0
            dv_agent_answer(r, g, f)
          end
        end
      end
      b.u64[w] = 0
      dv_bump()
    end
  end
endfn

fn dv_say r:i64 f:i64 s:buf
  x = dv_put(r, 2, s)
  if f != 0
    ch_add(f, 62, s)
  end
endfn

; device r asked agent g; the answer goes back, or that it may not
fn dv_agent_answer r:i64 g:i64 f:i64
  b = static ATB
  if dv_get(r, DV_ALLOWED) == 0
    n = atext(AT_DV_NOTALLOWED)
    s = slice b 0 n
    dv_say(r, f, s)
    ret
  end
  if agx_paused(g - 1) != 0
    n = atext(AT_CH_PAUSED)
    s = slice b 0 n
    dv_say(r, f, s)
    ret
  end
  x = agx_run(g - 1)
  if x == 3
    n = atext(AT_CH_LATER)
    s = slice b 0 n
    dv_say(r, f, s)
    ret
  end
  if x == 5
    ; the task runs in the agent's process: the answer goes back when it has ended (dv_tick)
    q = static DVAG
    q.u64[0] = 1
    q.u64[1] = r
    q.u64[2] = f
    ret
  end
  dv_agent_tell(r, f, x)
endfn

static DVAG 32
fn dv_agent_tell r:i64 f:i64 x:i64
  b = static ATB
  if x == 1
    ; it wants to change something: that is for the user of this device to approve
    n = atext(AT_CH_ASKS)
    s = slice b 0 n
    dv_say(r, f, s)
    ret
  end
  o = static CHR
  m = agx_report(o, 1000)
  if m == 0
    n = atext(AT_CH_NOTHING)
    s = slice b 0 n
    dv_say(r, f, s)
    ret
  end
  s = slice o 0 m
  dv_say(r, f, s)
endfn
