; media/play.p: what the music player, the film player and the recorder share. Compact P-Type.
;   the file     md_src says which file the decoders read (media/snd.p, media/mpg.p); snd_pull and mpg_pull, the two functions the
;                decoders ask for bytes with, are here and read it through the app SDK
;   the sound    md_out_...: one stream of sound going out. In a program it is a stream of the sound service (svc/sound.p), through
;                media/playprog.p, which defines the md_dev_ functions again. Inside the desktop (the simulator), or with no sound
;                service or no card, nothing is heard and the clock says how far the sound is: a film still plays, silently
;   the input    md_rec_...: sound coming in. In a program the sound service's; inside the desktop a steady tone, so that the recorder
;                can be tried there
; Every app that uses this is one program with its own copy; in the simulator all apps share one, and MD_OWNER says whose file it is.
const MD_INO 0       ; the file + 1
const MD_SIZE 1
const MD_FILM 2      ; 1: the sound belongs to a film (media/film.p)
const MD_OWNER 3     ; the window that chose the file, + 1
const MD_DEV 4       ; 1: the stream is the sound service's; 0: the clock
const MD_RATE 5      ; of the stream, after halving
const MD_CH 6
const MD_SENT 7      ; frames written since the stream was opened or emptied
const MD_HEARD 8     ; how many of them have been heard, as last looked
const MD_ROOM 9      ; how many more it takes now
const MD_PAUSE 10
const MD_T0 11       ; the clock: the tick it runs from, and the frames heard before that
const MD_ACC 12
const MD_HALF 13     ; a rate above 48000 is halved this often
const MD_VOL 14      ; 0 to 256, + 1; 0: not set, full
const MD_OPEN 15
const MD_DTAKEN 17   ; the service's last answer
const MD_DHEARD 18
const MD_DROOM 19
const MD_BLK 20      ; frames in a thirtieth of a second
const MD_RT0 21      ; the tone that stands in for a microphone: the tick it began, frames given, channels, where the tone is
const MD_RGIVEN 22
const MD_RCH 23
const MD_RPH 24
const MD_PULLS 25     ; how often the file was read from
const MD_WOFF 26      ; what each of the film's two windows holds: where in the file + 1 (26, 27) and how much (28, 29)
const MD_WN 28
static MDS 256
; a message for the service: the word 9, then frames
static MDM 512
; how loud each thirtieth of a second is, left and right, for the last two seconds written
static MDLV 1024

fn md_get k:i64 -> i64
  s = static MDS
  ret s.u64[k]
endfn

fn md_set k:i64 v:i64
  s = static MDS
  s.u64[k] = v
endfn

; ---------------------------------------------------------------- the file
fn md_src win:i64 ino:i64 film:i64
  md_set(MD_INO, ino + 1)
  md_set(MD_SIZE, afs_size(ino))
  md_set(MD_FILM, film)
  md_set(MD_OWNER, win + 1)
  md_set(MD_WOFF, 0)
  md_set(MD_WOFF + 1, 0)
endfn

; 1 while the decoders hold this window's file
fn md_mine win:i64 -> i64
  if md_get(MD_OWNER) == win + 1
    ret 1
  end
  ret 0
endfn

fn md_size -> i64
  ret md_get(MD_SIZE)
endfn

; up to 128 KiB of the file from off to dst[base ..]
fn md_pull off:i64 dst:buf base:i64 -> i64
  ino = md_get(MD_INO) - 1
  if ino < 0
    ret 0
  end
  if off < 0
    ret 0
  end
  n = imin(md_get(MD_SIZE) - off, 131072)
  if n <= 0
    ret 0
  end
  md_set(MD_PULLS, md_get(MD_PULLS) + 1)
  t = slice dst base n
  ret afs_read(ino, off, t, n)
endfn

fn snd_pull off:i64 -> i64
  if md_get(MD_FILM) != 0
    if mv_get(MV_DIRECT) == 0
      ret mpg_snd_pull(off)
    end
  end
  d = static SNIN
  ret md_pull(off, d, 0)
endfn

; a film has two windows on its file. Opening a short film asks for the same piece through both (its start, and its end for the
; length): the second is copied from the first, which costs a program far less than asking the desktop for the file again
fn mpg_pull off:i64 w:i64 -> i64
  d = static MVIN
  o = 1 - w
  n = 0
  if md_get(MD_WOFF + o) == off + 1
    n = md_get(MD_WN + o)
    a = o * 16384
    b = w * 16384
    for i 0 16384
      d.u64[b + i] = d.u64[a + i]
    end
  else
    n = md_pull(off, d, w * 131072)
  end
  md_set(MD_WOFF + w, off + 1)
  md_set(MD_WN + w, n)
  ret n
endfn

; ---------------------------------------------------------------- the sound service, when there is none: media/playprog.p has the real ones
fn md_dev_open rate:i64 ch:i64 -> i64
  ret -1
endfn

; what the service has taken, what was heard and what fits go into MD_DTAKEN, MD_DHEARD and MD_DROOM
fn md_dev_state -> i64
  ret -1
endfn

fn md_dev_set what:i64 v:i64 -> i64
  ret -1
endfn

fn md_dev_send m:buf -> i64
  ret -1
endfn

; ---------------------------------------------------------------- sound going out
fn md_now -> i64
  ret gget(G_TICK)
endfn

fn md_lv_clear
  l = static MDLV
  for i 0 128
    l.u64[i] = 0
  end
endfn

; start counting from nothing
fn md_out_mark
  md_set(MD_SENT, 0)
  md_set(MD_HEARD, 0)
  md_set(MD_ROOM, 0)
  md_set(MD_ACC, 0)
  md_set(MD_T0, md_now())
  md_lv_clear()
endfn

fn md_out_close
  if md_get(MD_OPEN) != 0
    if md_get(MD_DEV) != 0
      r = md_dev_set(3, 0)
    end
  end
  md_set(MD_OPEN, 0)
  md_set(MD_DEV, 0)
  md_set(MD_PAUSE, 0)
endfn

; open the stream: 16 bits, 1 or 2 channels. 1: it is heard; 0: it is not (no sound service, no card), and time goes by the clock
fn md_out_open rate:i64 ch:i64 -> i64
  md_out_close()
  h = 0
  loop
    if rate <= 48000
      break
    end
    rate = rate / 2
    h += 1
  end
  rate = imax(rate, 4000)
  md_set(MD_RATE, rate)
  md_set(MD_CH, clamp(ch, 1, 2))
  md_set(MD_HALF, h)
  md_set(MD_BLK, imax(rate / 30, 1))
  md_set(MD_OPEN, 1)
  if md_dev_open(rate, md_get(MD_CH)) == 0
    md_set(MD_DEV, 1)
    v = md_get(MD_VOL)
    if v != 0
      r = md_dev_set(0, v - 1)
    end
  end
  md_out_mark()
  ret md_get(MD_DEV)
endfn

; look how far the sound is. Called once before asking md_out_room, md_out_heard or md_out_level
fn md_out_poll
  if md_get(MD_OPEN) == 0
    ret
  end
  rate = md_get(MD_RATE)
  sent = md_get(MD_SENT)
  if md_get(MD_DEV) != 0
    if md_dev_state() == 0
      ; what the service has taken and not yet let out is still to come. (Its own count of what was heard also counts the silence
      ; of a stream that ran dry or began late: going by that alone, the end of a recording was cut off by as much)
      hd = clamp(sent - (md_get(MD_DTAKEN) - md_get(MD_DHEARD)), md_get(MD_HEARD), sent)
      md_set(MD_HEARD, hd)
      ; up to a second ahead, so that a slow turn of the app does not leave the card without sound
      md_set(MD_ROOM, clamp(rate - (sent - hd), 0, md_get(MD_DROOM)))
      ret
    end
    ; the service is gone: go on by the clock from where the sound was
    md_set(MD_DEV, 0)
    md_set(MD_ACC, md_get(MD_HEARD))
    md_set(MD_T0, md_now())
  end
  hd = md_get(MD_ACC)
  if md_get(MD_PAUSE) == 0
    hd += (md_now() - md_get(MD_T0)) * rate / 30
    if hd >= sent
      ; nothing left to hear: the clock waits for the next frames
      hd = sent
      md_set(MD_ACC, sent)
      md_set(MD_T0, md_now())
    end
  end
  md_set(MD_HEARD, hd)
  md_set(MD_ROOM, imax(hd + rate / 2 - sent, 0))
endfn

; how many frames of the file's own rate fit now: the stream is kept half a second ahead
fn md_out_room -> i64
  ret md_get(MD_ROOM) << md_get(MD_HALF)
endfn

; how many frames, at the file's own rate, have been heard since the stream was opened or emptied
fn md_out_heard -> i64
  ret md_get(MD_HEARD) << md_get(MD_HALF)
endfn

; 1 when all that was written has been heard
fn md_out_idle -> i64
  if md_get(MD_HEARD) >= md_get(MD_SENT)
    ret 1
  end
  ret 0
endfn

; how loud the sound is that is heard now, 0 to 32767, on side k (0 left, 1 right)
fn md_out_level k:i64 -> i64
  if md_get(MD_OPEN) == 0
    ret 0
  end
  if md_get(MD_PAUSE) != 0
    ret 0
  end
  if md_get(MD_HEARD) >= md_get(MD_SENT)
    ret 0
  end
  l = static MDLV
  e = (md_get(MD_HEARD) / md_get(MD_BLK)) & 63
  ret l.u64[e * 2 + (k & 1)]
endfn

; the frames f0 .. f0 + n of pcm (16 bits, the stream's channels) go out; n is at most what md_out_room said
fn md_out_write pcm:buf f0:i64 n:i64
  if md_get(MD_OPEN) == 0
    ret
  end
  m = static MDM
  l = static MDLV
  ch = md_get(MD_CH)
  h = md_get(MD_HALF)
  step = 1 << h
  blk = md_get(MD_BLK)
  dev = md_get(MD_DEV)
  sent = md_get(MD_SENT)
  most = 124 / ch
  i = f0
  last = f0 + n
  loop
    if i + step > last
      break
    end
    k = imin((last - i) >> h, most)
    ; a new thirtieth of a second starts from silence
    e = (sent / blk) & 63
    if (sent + k) / blk != sent / blk
      e2 = ((sent + k) / blk) & 63
      l.u64[e2 * 2] = 0
      l.u64[e2 * 2 + 1] = 0
    end
    pl = l.u64[e * 2]
    pr = l.u64[e * 2 + 1]
    m.u64[0] = 9
    for j 0 k
      a = 0
      b = 0
      for q 0 step
        p = (i + q) * ch
        v = pcm.u16[p]
        a += sar(v << 48, 48)
        if ch == 2
          v = pcm.u16[p + 1]
          b += sar(v << 48, 48)
        end
      end
      a = sar(a, h)
      b = sar(b, h)
      if ch == 2
        m.u16[4 + j * 2] = a & 65535
        m.u16[5 + j * 2] = b & 65535
      else
        m.u16[4 + j] = a & 65535
        b = a
      end
      if a < 0
        a = 0 - a
      end
      if b < 0
        b = 0 - b
      end
      pl = imax(pl, a)
      pr = imax(pr, b)
      i += step
    end
    l.u64[e * 2] = pl
    l.u64[e * 2 + 1] = pr
    if dev != 0
      nb = 8 + k * ch * 2
      t = slice m 0 nb
      r = md_dev_send(t)
    end
    sent += k
  end
  md_set(MD_ROOM, imax(md_get(MD_ROOM) - (sent - md_get(MD_SENT)), 0))
  md_set(MD_SENT, sent)
endfn

fn md_out_pause on:i64
  if md_get(MD_OPEN) == 0
    ret
  end
  if on != 0
    on = 1
  end
  if md_get(MD_PAUSE) == on
    ret
  end
  md_out_poll()
  md_set(MD_PAUSE, on)
  if md_get(MD_DEV) != 0
    r = md_dev_set(1, on)
  end
  md_set(MD_ACC, md_get(MD_HEARD))
  md_set(MD_T0, md_now())
endfn

; how loud, 0 to 100
fn md_out_vol v:i64
  v = clamp(v, 0, 100) * 256 / 100
  md_set(MD_VOL, v + 1)
  if md_get(MD_OPEN) != 0
    if md_get(MD_DEV) != 0
      r = md_dev_set(0, v)
    end
  end
endfn

; forget what has not been heard yet: after a jump
fn md_out_flush
  if md_get(MD_OPEN) == 0
    ret
  end
  if md_get(MD_DEV) != 0
    r = md_dev_set(2, 0)
  end
  md_out_mark()
endfn

; ---------------------------------------------------------------- sound coming in, when there is no service: a tone of 440 a second
; start to listen on 1 or 2 channels: the rate, or below nothing: -19 nothing to record from, -16 another program records
fn md_rec_open ch:i64 -> i64
  md_set(MD_RT0, md_now())
  md_set(MD_RGIVEN, 0)
  md_set(MD_RCH, clamp(ch, 1, 2))
  md_set(MD_RPH, 0)
  ret 44100
endfn

; up to `most` frames of what was heard into dst (16 bits); how many
fn md_rec_take dst:buf most:i64 -> i64
  due = (md_now() - md_get(MD_RT0)) * 1470 - md_get(MD_RGIVEN)
  n = clamp(due, 0, most)
  ch = md_get(MD_RCH)
  ph = md_get(MD_RPH)
  for i 0 n
    ; a triangle between -8000 and 8000
    ph = (ph + 440) % 44100
    v = ph * 32000 / 44100
    if v > 16000
      v = 32000 - v
    end
    v = (v - 8000) & 65535
    if ch == 2
      dst.u16[i * 2] = v
      dst.u16[i * 2 + 1] = v
    else
      dst.u16[i] = v
    end
  end
  md_set(MD_RPH, ph)
  md_set(MD_RGIVEN, md_get(MD_RGIVEN) + n)
  ret n
endfn

fn md_rec_close
endfn
