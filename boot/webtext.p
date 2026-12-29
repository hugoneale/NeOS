; boot/webtext.p: from an HTTP answer to the text of its page, for the Terminal's `fetch` (boot/web.p): past the headers, a body
; sent in chunks made whole, then the text without tags, scripts and styles, a new line where a paragraph, heading, list item or
; table row starts. Only ASCII is kept. It reads what a stranger's server sent: every access is checked by the language, and it
; writes nowhere but into the buffer it is given.
; WEBS words: 0 reading position, 1 writing position, 2 inside a tag, 3 skipping until this closing name (packed), 4 last was a space,
; 5 last was a new line
static WEBS 64

fn wb_lower c:i64 -> i64
  r = c
  if uge c 65
    if ule c 90
      r = add c 32
    end
  end
  ret r
endfn

; where the n bytes at a hold the word (k letters packed lowest first, lower case), from offset from on; n when nowhere
fn wb_find a:i64 n:i64 from:i64 word:i64 k:i64 -> i64 !hw
  if ult n k
    ret n
  end
  w = phys a n
  lim = sub n k
  i = from
  while ule i lim
    ok = 1
    for j 0 k
      p = add i j
      c = ld8 w p
      c = call wb_lower c
      sh = shl j 3
      want = shr word sh
      want = and want 255
      if ne c want
        ok = 0
      end
    end
    if ne ok 0
      ret i
    end
    i = add i 1
  end
  ret n
endfn

; a body sent in chunks (each: its length in hexadecimal, a line end, the bytes, a line end) made whole in place.
; Returns its new end.
fn wb_dechunk a:i64 n:i64 b:i64 -> i64 !hw
  w = phys a n
  rd = b
  wr = b
  loop
    sz = 0
    digits = 0
    loop
      if uge rd n
        break
      end
      c = ld8 w rd
      c = call wb_lower c
      v = 99
      if uge c 48
        if ule c 57
          v = sub c 48
        end
      end
      if uge c 97
        if ule c 102
          v = sub c 87
        end
      end
      if eq v 99
        break
      end
      sz = shl sz 4
      sz = or sz v
      digits = add digits 1
      rd = add rd 1
    end
    if eq digits 0
      break
    end
    ; the rest of the line
    loop
      if uge rd n
        break
      end
      c = ld8 w rd
      rd = add rd 1
      if eq c 10
        break
      end
    end
    if eq sz 0
      break
    end
    for i 0 sz
      if ult rd n
        c = ld8 w rd
        st8 w wr c
        wr = add wr 1
        rd = add rd 1
      end
    end
    ; the line end after the bytes
    for i 0 2
      if ult rd n
        c = ld8 w rd
        if ule c 13
          rd = add rd 1
        end
      end
    end
    if uge rd n
      break
    end
  end
  ret wr
endfn

fn wb_emit dst:buf mx:i64 c:i64
  s = static WEBS
  o = ld64 s 1
  if uge o mx
    ret
  end
  if eq c 10
    nl = ld64 s 5
    if ne nl 0
      ret
    end
    if eq o 0
      ret
    end
    st8 dst o 10
    o = add o 1
    st64 s 1 o
    st64 s 5 1
    st64 s 4 1
    ret
  end
  if eq c 32
    sp = ld64 s 4
    if ne sp 0
      ret
    end
    st8 dst o 32
    o = add o 1
    st64 s 1 o
    st64 s 4 1
    ret
  end
  st8 dst o c
  o = add o 1
  st64 s 1 o
  st64 s 4 0
  st64 s 5 0
endfn

; the name of the tag that starts at offset i (after the '<'), lower case, at most 7 letters packed, '/' included
fn wb_tag w:buf n:i64 i:i64 -> i64
  r = 0
  for k 0 7
    p = add i k
    if ult p n
      c = ld8 w p
      c = call wb_lower c
      okc = 0
      if uge c 97
        if ule c 122
          okc = 1
        end
      end
      if uge c 48
        if ule c 57
          okc = 1
        end
      end
      if eq c 47
        if eq k 0
          okc = 1
        end
      end
      if eq okc 0
        ret r
      end
      sh = shl k 3
      c = shl c sh
      r = or r c
    end
  end
  ret r
endfn

; does this tag start a new line of text? p, br, div, li, tr, h1 to h6, title, and their closing forms
fn wb_breaks t:i64 -> i64
  f = and t 255
  if eq f 47
    t = shr t 8
  end
  if eq t 0x70
    ret 1
  end
  if eq t 0x7262
    ret 1
  end
  if eq t 0x766964
    ret 1
  end
  if eq t 0x696c
    ret 1
  end
  if eq t 0x7274
    ret 1
  end
  if eq t 0x656c746974
    ret 1
  end
  f = and t 255
  if eq f 0x68
    d = shr t 8
    if uge d 49
      if ule d 54
        ret 1
      end
    end
  end
  ret 0
endfn

; the text of the page in the bytes b..e of a, without its tags, scripts and styles, into dst (at most mx bytes); its length
fn wb_text a:i64 e:i64 b:i64 dst:buf mx:i64 -> i64 !hw
  s = static WEBS
  for i 0 8
    st64 s i 0
  end
  if uge b e
    ret 0
  end
  w = phys a e
  i = b
  while ult i e
    o = ld64 s 1
    if uge o mx
      break
    end
    c = ld8 w i
    skip = ld64 s 3
    intag = ld64 s 2
    if eq c 60
      i1 = add i 1
      t = call wb_tag w e i1
      if ne skip 0
        if eq t skip
          st64 s 3 0
          st64 s 2 1
        end
      else
        st64 s 2 1
        ; "script" and "style": everything up to "/script", "/style" is not text
        if eq t 0x747069726373
          st64 s 3 0x7470697263732f
        end
        if eq t 0x656c797473
          st64 s 3 0x656c7974732f
        end
        br = call wb_breaks t
        if ne br 0
          call wb_emit dst mx 10
        end
      end
    else
      if eq skip 0
        if ne intag 0
          if eq c 62
            st64 s 2 0
          end
        else
          if ule c 32
            call wb_emit dst mx 32
          else
            if ult c 127
              call wb_emit dst mx c
            end
          end
        end
      else
        if ne intag 0
          if eq c 62
            st64 s 2 0
          end
        end
      end
    end
    i = add i 1
  end
  o = ld64 s 1
  ret o
endfn

; a number in decimal digits from offset i of w (n bytes); stops at the first other byte
fn wb_num w:buf n:i64 i:i64 -> i64
  v = 0
  while ult i n
    c = ld8 w i
    if ult c 48
      break
    end
    if ugt c 57
      break
    end
    v = mul v 10
    c = sub c 48
    v = add v c
    i = add i 1
  end
  ret v
endfn

; the answer of got bytes at ra: past its headers, made whole if it came in chunks, its text into dst (at most mx bytes); its length
fn wb_page ra:i64 got:i64 dst:buf mx:i64 -> i64 !hw
  if ult got 16
    ret 0
  end
  b = call wb_find ra got 0 0x0a0d0a0d 4
  if uge b got
    ret 0
  end
  ck = call wb_find ra b 0 0x64656b6e756863 7
  hdr = b
  b = add b 4
  e = got
  if ult ck hdr
    e = call wb_dechunk ra got b
  end
  r = call wb_text ra e b dst mx
  ret r
endfn
