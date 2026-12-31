; prog/hive.p: the Hive (apps/panels.p, hive_draw) as a program of its own: the agents and what each is doing, the one switch that
; stops them all, the question that waits with Allow and Deny, the record, and the conversations with VEGA and with each agent.
; Its rights are ag (the agents: it may pause them and answer what they ask, as the Task Manager may), nx (the conversations) and
; op. A conversation is read and written through the desktop and named by a number the desktop checks, so this program has no
; right to the user's files.
fn app_init win:i64
endfn

fn app_key win:i64 c:i64 mods:i64
  hive_key(win, c)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  hive_click(win, hit)
endfn

fn app_draw win:i64 w:i64 h:i64
  hive_draw(win, 0, 0, w, h)
endfn

; the desktop opens the panel on a page: the low four bits, and above them with whom (0 VEGA, 1.. an agent)
fn app_show win:i64 a:i64
  r = hive_show(a & 15, a >> 4)
endfn

; a page asked for from inside the panel is this window's own
fn hive_show p:i64 who:i64 -> i64
  win = env(0)
  as_set(win, HV_PAGE, p)
  if p == 1
    hive_with(win, who)
  end
  ret win
endfn

; the Devices panel's line is not this program's
fn dev_send win:i64
endfn

; a line of text can be pasted into
fn app_right win:i64 hit:i64
  ctx_field(win, hit, 1)
endfn
