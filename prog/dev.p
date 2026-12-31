; prog/dev.p: Devices (apps/panels.p, dev_draw) as a program of its own: this device, the paired ones and how they are, pairing
; by comparing six digits, what was said with a device, and what it may do here. Its right is nx (looks, devices and chats);
; it opens Settings at the Network page. It sees a paired device's figures and name, never its keys, and it reads what was said
; through the desktop, so it needs no right to the user's files.
; The desktop itself still brings this panel up when another device waits for an answer (dev_watch)
fn app_init win:i64
endfn

; the line being written to the open device; Enter sends it
fn app_key win:i64 c:i64 mods:i64
  if as_get(win, DEV_SEL) == 0
    ret
  end
  if c == 13
    dev_send(win)
    ret
  end
  chat_key(win, c)
endfn

fn app_click win:i64 hit:i64 x:i64 y:i64
  dev_click(win, hit)
endfn

fn app_draw win:i64 w:i64 h:i64
  dev_draw(win, 0, 0, w, h)
endfn

; the Hive's conversations are not this program's
fn chat_send win:i64
endfn

; a message to a device can be pasted into
fn app_right win:i64 hit:i64
  ctx_field(win, hit, as_get(win, DEV_SEL))
endfn
