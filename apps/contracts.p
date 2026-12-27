; apps/contracts.p: the Engram contracts (roadmap E.1). What NeOS knows about its user is kept as claims: records that cannot be
; written without the time they were learned, where they came from, how sure NeOS is, and what sort of knowledge they are. The
; P-Type compiler refuses a program that leaves one out or passes a plain number off as one (P-Language docs/LANGUAGE.md,
; "Contract types"). This file holds the schemas, the one writer of each, and the reading of the memory file as claims.
; Every claim starts with  at:time  src:src  conf:conf  epi:epi.
;   Memory  one line of /home/neo/Engram/memory.txt (apps/engram.p). The file stays text and stays the memory: this is how it is read
;   Node    the personal graph: a person, place, thing, project or preference
;   Edge    the personal graph: how one node stands to another
;   Intent  an intent event: what a decoder or a prediction takes the user to want. Never the user's own statement (rule 6)
;   Audit   the audit log: who read or changed which memory, and when. Not a claim: it has no confidence, it is what happened
; Only Memory is in use. Nothing fills a graph, sends an intent or keeps an audit log yet: these are the forms they must take.
claim Memory num:4 kind:4 words:4 len:4 end
claim Node id:8 kind:4 label:4 end
claim Edge from:8 to:8 rel:4 end
claim Intent kind:4 expires:time target:8 end
struct Audit at:time who:src subject:8 what:4 end
struct Stamp at:time src:src conf:conf epi:epi end
enum NodeKind person place thing project preference end
enum Rel is has likes dislikes knows made uses part_of end
enum AuditWhat read told corrected forgot wiped switched end
const CT_DAY 86400
static CTM 64       ; the claim of the line eg_line read last
static CTS 32       ; the stamp the next graph or intent claim is written with
static CTO 256      ; a claim written back as a line of the file

; ---------------------------------------------------------------- the memory file read as claims
fn ct_digit t:buf p -> i64
  c = t[p]
  if c < 48
    ret -1
  end
  if c > 57
    ret -1
  end
  ret c - 48
endfn

; the date "2026-12-27" at d (before b) as a time. A line with no date, a date that is not one, and 1970-01-01, which is what a
; machine with no clock writes, are all Time.unknown: the claim says that it does not know, it does not say 1970
fn ct_date t:buf d b -> time
  u = time(Time.unknown)
  if d + 10 > b
    ret u
  end
  v = 0
  k = 0
  while k < 10
    c = t[d + k]
    dash = 0
    if k == 4
      dash = 1
    end
    if k == 7
      dash = 1
    end
    if dash == 1
      if c != 45
        ret u
      end
    else
      g = ct_digit(t, d + k)
      if g < 0
        ret u
      end
      v = v * 10 + g
    end
    k += 1
  end
  m = v / 100 % 100
  day = v % 100
  if m < 1
    ret u
  end
  if m > 12
    ret u
  end
  if day < 1
    ret u
  end
  if day > 31
    ret u
  end
  days = cal_from_ymd(v)
  if days <= 0
    ret u
  end
  ret time(days * CT_DAY)
endfn

; the confidence written after the date, "2026-12-30 620 |": 0 to 1000, or -1 when there is none
fn ct_sure t:buf d b -> i64
  p = d + 10
  if p + 1 >= b
    ret -1
  end
  if t[p] != 32
    ret -1
  end
  p += 1
  v = 0
  n = 0
  while p < b
    g = ct_digit(t, p)
    if g < 0
      break
    end
    v = v * 10 + g
    n += 1
    if n > 4
      ret -1
    end
    p += 1
  end
  if n == 0
    ret -1
  end
  if v > Conf.max
    ret -1
  end
  ret v
endfn

; The line eg_line has just read, as a claim in CTM. 1 when it is one.
;   told     the user said it, in those words: source told, stated, as sure as can be
;   old      what a memory said before it was corrected: the same, superseded
;   noticed  worked out from use: source noticed, inferred, and it must say how sure, as a number from 0 to 1000 after its date.
;            A noticed line with no number is not a claim (0): NeOS does not guess how sure it was
; A told line with a number (only written by hand) keeps it as its confidence; an old line with one is read as noticed.
; The source's reference is the memory's number. Numbers are used again after a forget, so number and time together name a memory.
fn ct_memory -> i64
  t = static EGT
  x = static EGS
  m = static CTM
  num = x.u64[1]
  kind = x.u64[2]
  ts = x.u64[3]
  n = x.u64[4]
  d = x.u64[6]
  b = ts
  while b > d
    b -= 1
    if t[b] == 124
      break
    end
  end
  at = ct_date(t, d, b)
  sure = ct_sure(t, d, b)
  if kind > 2
    ret 0
  end
  sk = Src.told
  ek = Epi.stated
  if kind == 1
    ek = Epi.superseded
  end
  if kind == 2
    if sure < 0
      ret 0
    end
    ek = Epi.inferred
  end
  if sure < 0
    sure = Conf.max
  else
    if kind != 0
      sk = Src.noticed
    end
  end
  s = src(sk, num)
  c = conf(sure)
  e = epi(ek)
  know m Memory 0 at=at src=s conf=c epi=e num=num kind=kind words=ts len=n
  ret 1
endfn

fn ct_putc o:buf p c -> i64
  if p < len(o)
    o[p] = c
  end
  ret p + 1
endfn

fn ct_putn o:buf p v -> i64
  k = 1
  while v / k >= 10
    k = k * 10
  end
  while k > 0
    p = ct_putc(o, p, 48 + v / k % 10)
    k = k / 10
  end
  ret p
endfn

; The claim in CTM written back into CTO as a line of the file; its length. For a line in the file's own form this gives the
; same bytes eg_line read, which is the check that reading a memory as a claim loses nothing.
fn ct_text -> i64
  t = static EGT
  m = static CTM
  o = static CTO
  at = get m Memory.at 0
  s = get m Memory.src 0
  c = get m Memory.conf 0
  e = get m Memory.epi 0
  num = get m Memory.num 0
  ts = get m Memory.words 0
  n = get m Memory.len 0
  p = ct_putn(o, 0, num)
  p = ct_putc(o, p, 32)
  word = 0x646c6f74
  wl = 4
  if e == epi(Epi.superseded)
    word = 0x646c6f
    wl = 3
  else
    if srckind(s) == Src.noticed
      word = 0x64656369746f6e
      wl = 7
    end
  end
  k = 0
  while k < wl
    p = ct_putc(o, p, word >> k * 8 & 255)
    k += 1
  end
  p = ct_putc(o, p, 32)
  if at != time(Time.unknown)
    if p + 10 <= len(o)
      cal_stamp(o, p, raw(at) / CT_DAY)
    end
    p += 10
    p = ct_putc(o, p, 32)
  end
  shown = 0
  if srckind(s) == Src.noticed
    shown = 1
  end
  if c != conf(Conf.max)
    shown = 1
  end
  if shown == 1
    p = ct_putn(o, p, raw(c))
    p = ct_putc(o, p, 32)
  end
  p = ct_putc(o, p, 124)
  p = ct_putc(o, p, 32)
  k = 0
  while k < n
    p = ct_putc(o, p, t[ts + k])
    k += 1
  end
  ret p
endfn

; ---------------------------------------------------------------- the graph, intents and the audit log: one writer each
; A function takes six values, so a graph or intent claim is written in two steps: ct_stamp says when, from where, how sure and
; what sort, and the writer that follows uses the stamp up. A writer with no stamp before it stops the program.
fn ct_stamp at:time s:src c:conf e:epi
  g = static CTS
  put g Stamp.at 0 at
  put g Stamp.src 0 s
  put g Stamp.conf 0 c
  put g Stamp.epi 0 e
endfn

fn ct_spent
  g = static CTS
  g.u64[0] = 0
  g.u64[1] = 0
  g.u64[2] = 0
endfn

fn ct_node b:buf base id kind label
  g = static CTS
  at = get g Stamp.at 0
  s = get g Stamp.src 0
  c = get g Stamp.conf 0
  e = get g Stamp.epi 0
  assert kind u< NodeKind.count
  know b Node base at=at src=s conf=c epi=e id=id kind=kind label=label
  ct_spent()
endfn

fn ct_edge b:buf base from to rel
  g = static CTS
  at = get g Stamp.at 0
  s = get g Stamp.src 0
  c = get g Stamp.conf 0
  e = get g Stamp.epi 0
  assert rel u< Rel.count
  know b Edge base at=at src=s conf=c epi=e from=from to=to rel=rel
  ct_spent()
endfn

; An intent is what something took the user to want. It is never what the user said: an intent stamped as stated, or as coming
; from the user's own words, stops the program, and so does one that is still good after it expires. 1 from ct_intent_live
; says only that the intent may be shown or offered; it is not an approval of anything (docs/RULES.md, rule 6).
fn ct_intent b:buf base kind target expires:time
  g = static CTS
  at = get g Stamp.at 0
  s = get g Stamp.src 0
  c = get g Stamp.conf 0
  e = get g Stamp.epi 0
  assert srckind(s) != Src.told
  ok = 0
  if e == epi(Epi.predicted)
    ok = 1
  end
  if e == epi(Epi.inferred)
    ok = 1
  end
  assert ok == 1
  assert expires > at
  know b Intent base at=at src=s conf=c epi=e kind=kind expires=expires target=target
  ct_spent()
endfn

fn ct_intent_live b:buf base now:time -> i64
  x = get b Intent.expires base
  if now < x
    ret 1
  end
  ret 0
endfn

; who did what, and when; ct_audit_of then says to which memory (a function takes six values)
fn ct_audit b:buf base at:time who:src what
  assert what u< AuditWhat.count
  put b Audit.at base at
  put b Audit.who base who
  put b Audit.subject base 0
  put b Audit.what base what
endfn

fn ct_audit_of b:buf base subject
  put b Audit.subject base subject
endfn
