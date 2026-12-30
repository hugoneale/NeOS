; apps/chat.p: saved conversations with VEGA and the agents, for the chat panels and the Terminal's `chat`.
; A conversation is a text file, /home/neo/Chats/<who>-<n>.txt, so it is kept on the sealed drive, can be read in the Editor and is gone
; when it is deleted. A line that starts with "> " is what the user wrote, "< " what was answered; a line with two blanks goes on.
; VEGA answers with the language model when the image has one, and otherwise says that it has none; changes to the look it can do
; without (apps/look.p), and so can every agent. Otherwise an agent answers by doing its job and reporting it.
; `who`: 0 VEGA, 1 and up the agents in the order of agx_name. `f` is the conversation's file.
const CH_MAX 24
const CH_FULL 8000
static CHL 192
static CHT 8192
static CHN 64
; 0 the conversation that waits for the model's answer, or 0; 1 where that answer starts in the transcript
static CHW 32

fn ch_dir make:i64 -> i64
  b = static ATB
  n = atext(AT_CH_DIR)
  s = slice b 0 9
  h = afs_resolve(1, s)
  if h == 0
    ret 0
  end
  m = n - 10
  s = slice b 10 m
  d = vfs_find(h, s)
  if d == 0
    if make != 0
      d = vfs_make(h, s, VKIND_DIR)
    end
  end
  ret d
endfn

fn ch_low c:i64 -> i64
  if c >= 65
    if c <= 90
      ret c + 32
    end
  end
  ret c
endfn

; conversations there are; ch_file gives them in the order of their names
fn ch_count -> i64
  d = ch_dir(0)
  if d == 0
    ret 0
  end
  l = static CHL
  ret vfs_list(d, l)
endfn

fn ch_file i:i64 -> i64
  if i >= ch_count()
    ret 0
  end
  l = static CHL
  ret l.u64[i]
endfn

; name of who into dst, as the interface shows it
fn ch_who_name w:i64 dst:buf -> i64
  if w > 0
    ret agx_name(w - 1, dst)
  end
  ret app_name(A_VEGA, dst)
endfn

fn ch_whos -> i64
  ret 1 + agx_count()
endfn

; with whom conversation f is, from its file name
fn ch_who f:i64 -> i64
  fnm = static CHT
  nm = static CHN
  n = vfs_name(f, fnm)
  for w 1 ch_whos()
    m = ch_who_name(w, nm)
    same = 0
    if m < n
      same = 1
      for k 0 m
        if ch_low(nm[k]) != fnm[k]
          same = 0
        end
      end
    end
    if same != 0
      ret w
    end
  end
  ret 0
endfn

; 1 when f is one of the conversations
fn ch_is f:i64 -> i64
  if f == 0
    ret 0
  end
  for i 0 ch_count()
    if ch_file(i) == f
      ret 1
    end
  end
  ret 0
endfn

; what was said in conversation f, into b: how many bytes (the Hive's own program gets the end of it from the desktop)
fn ch_text f:i64 b:buf -> i64
  ret afs_read(f, 0, b, 8192)
endfn

; a new conversation with who; its file, or 0 when there is no room
fn ch_new w:i64 -> i64
  d = ch_dir(1)
  if d == 0
    ret 0
  end
  if ch_count() >= CH_MAX
    ret 0
  end
  nm = static CHN
  m = ch_who_name(w, nm)
  for k 0 m
    nm[k] = ch_low(nm[k])
  end
  nm[m] = 45
  for i 1 100
    p = uw_utoa(nm, m + 1, i)
    nm[p] = 46
    nm[p + 1] = 116
    nm[p + 2] = 120
    nm[p + 3] = 116
    ln = p + 4
    s = slice nm 0 ln
    f = vfs_make(d, s, VKIND_FILE)
    if f != 0
      ret f
    end
  end
  ret 0
endfn

; add a message: mark 62 the user's, 60 an answer
fn ch_add f:i64 mark:i64 s:buf
  t = static CHT
  n = len(s)
  if n > 6000
    n = 6000
  end
  ; full: the oldest half goes, from the start of a message on
  sz = afs_size(f)
  if sz + n * 2 + 4 > CH_FULL
    g = afs_read(f, sz / 2, t, 8192)
    a = 0
    while a < g
      if t[a] == 10
        if a + 1 < g
          if t[a + 1] != 32
            a += 1
            break
          end
        end
      end
      a += 1
    end
    r = g - a
    k = slice t a r
    vfs_trunc(f, 0)
    afs_write(f, 0, k, r)
    sz = r
  end
  t[0] = mark
  t[1] = 32
  p = 2
  while n > 0
    if s[n - 1] > 32
      break
    end
    n -= 1
  end
  for i 0 n
    if p < 8186
      c = s[i]
      if c >= 32
        t[p] = c
        p += 1
      end
      if c == 10
        t[p] = 10
        t[p + 1] = 32
        t[p + 2] = 32
        p += 3
      end
    end
  end
  t[p] = 10
  p += 1
  afs_write(f, sz, t, p)
endfn

fn ch_add_key f:i64 k:i64
  b = static ATB
  n = atext(k)
  s = slice b 0 n
  ch_add(f, 60, s)
endfn

; send s in conversation f. 0 answered, 1 the answer is being worked on (ch_busy), 2 an agent waits for the user's yes or no
; (agx_pending, agx_approve), 3 not sent: another answer is still coming
fn ch_send f:i64 s:buf -> i64
  if ch_busy() != 0
    ret 3
  end
  if vega_busy() != 0
    ret 3
  end
  w = ch_who(f)
  n = len(s)
  if n > 200
    n = 200
  end
  s = slice s 0 n
  ch_add(f, 62, s)
  if w == 0
    ; what it is told to remember, to correct and to forget (apps/engram.p)
    if tr_say(f, s) != 0
      ret 0
    end
    if hb_say(f, s) != 0
      ret 0
    end
    if eg_say(f, s) != 0
      ret 0
    end
    r = lk_say(s)
    if r != 0
      ch_add_key(f, AT_LK_TRY + r - 1)
      ret 0
    end
    if vega_present() == 0
      if eg_answer(f, s) != 0
        ret 0
      end
      ch_add_key(f, AT_CH_NOMODEL)
      ret 0
    end
    ; the model reads the memories that fit the question in front of it
    cn = eg_context(s)
    ec = static EGC
    vega_context(ec, cn)
    for i 0 n
      vega_key(s[i])
    end
    vega_key(13)
    c = static CHW
    c.u64[0] = f
    c.u64[1] = vg_get(2)
    c.u64[2] = 0
    ret 1
  end
  if agx_paused(w - 1) != 0
    ch_add_key(f, AT_CH_PAUSED)
    ret 0
  end
  ; any agent can change the interface when its user asks for it: checked, tried for 20 seconds and taken back like every change
  r = lk_say(s)
  if r != 0
    ch_add_key(f, AT_LK_TRY + r - 1)
    ret 0
  end
  ; the words go to the language model with this agent's tools; without a model the agent's fixed steps run at once
  r = agx_ask(w - 1, s)
  if r == 3
    ch_add_key(f, AT_CH_LATER)
    ret 0
  end
  if r == 5
    c = static CHW
    c.u64[0] = f
    c.u64[1] = 0
    c.u64[2] = 1
    ret 1
  end
  ret ch_agent_done(f, r)
endfn

; what an agent's task left behind goes into conversation f. r is its result (agx_run): 1 means it waits for the user
fn ch_agent_done f:i64 r:i64 -> i64
  how = agx_how()
  o = static CHR
  if r != 1
    if how == 1
      ; the proposal was already said when it was made
      how = 0
    end
  end
  if how == 1
    ; "The language model proposed the tool journal_read." so the user sees what they are asked to allow
    b = static ATB
    n = atext(AT_CH_TOOL)
    for i 0 n
      o[i] = b[i]
    end
    o[n] = 32
    n += 1
    t = slice o n 40
    n += agx_chosen(t)
    o[n] = 46
    n += 1
    a = slice o 0 n
    ch_add(f, 60, a)
  end
  if r == 1
    ch_add_key(f, AT_CH_ASKS)
    ret 2
  end
  if how == 3
    ch_add_key(f, AT_CH_FIXED)
  end
  m = agx_report(o, 1500)
  if m == 0
    ch_add_key(f, AT_CH_NOTHING)
    ret 0
  end
  a = slice o 0 m
  ch_add(f, 60, a)
  ret 0
endfn
static CHR 1504

; the conversation that waits for its answer, or 0
fn ch_busy -> i64
  c = static CHW
  ret c.u64[0]
endfn

; every shell tick: the model's answer goes into the file once it is whole
fn ch_tick
  c = static CHW
  f = c.u64[0]
  if f == 0
    ret
  end
  if c.u64[2] != 0
    ; an agent's request: the model chooses a tool, the harness runs it, then the report is the answer
    if agx_thinking() != 0
      ret
    end
    c.u64[0] = 0
    c.u64[2] = 0
    if vfs_kind(f) != VKIND_FILE
      ret
    end
    r = 0
    if agx_pending() != 0
      r = 1
    end
    ch_agent_done(f, r)
    ret
  end
  if vega_busy() != 0
    ret
  end
  c.u64[0] = 0
  a = c.u64[1]
  e = vg_get(2)
  if e < a
    ; the transcript started again in the middle
    a = 0
  end
  if vfs_kind(f) != VKIND_FILE
    ret
  end
  o = static VG_OUT
  n = e - a
  s = slice o a n
  ch_add(f, 60, s)
endfn
