; Twin Core: where a guest's bytes come from and go to (docs/TWIN.md). A source is either a run of the PC's memory or an
; open file of NeOS's file system. The Linux loader reads a kernel image and a RAM disk from sources, and a guest's drive
; is one. Eight at most.
static HVSR 512
; 8 words each: 0 kind (0 free, 1 memory, 2 file), 1 the address or the file's handle, 2 length in bytes

fn hv_src_new kind:i64 where:i64 len:i64 -> i64
  t = static HVSR
  for i 0 8
    k = shl i 3
    x = ld64 t k
    if eq x 0
      st64 t k kind
      k1 = add k 1
      st64 t k1 where
      k2 = add k 2
      st64 t k2 len
      ret i
    end
  end
  ret -1
endfn

fn hv_src_mem base:i64 len:i64 -> i64
  r = call hv_src_new 1 base len
  ret r
endfn

; fd: a file opened with vfs_open; it stays the caller's to close
fn hv_src_file fd:i64 len:i64 -> i64
  r = call hv_src_new 2 fd len
  ret r
endfn

fn hv_src_free id:i64
  if ult id 8
    t = static HVSR
    k = shl id 3
    st64 t k 0
  end
endfn

fn hv_src_len id:i64 -> i64
  if uge id 8
    ret 0
  end
  t = static HVSR
  k = shl id 3
  k = add k 2
  r = ld64 t k
  ret r
endfn

fn hv_src_where id:i64 -> i64
  if uge id 8
    ret 0
  end
  t = static HVSR
  k = shl id 3
  k = add k 1
  r = ld64 t k
  ret r
endfn

; n bytes (at most 4096, not across a page of the PC's memory at pa) between the source at off and the PC's memory at pa.
; wr 1: into the source. Returns 1, or 0 when the range is outside the source or the file system refused
fn hv_src_rw id:i64 off:i64 n:i64 pa:i64 wr:i64 -> i64 !hw
  if uge id 8
    ret 0
  end
  t = static HVSR
  k = shl id 3
  kind = ld64 t k
  k1 = add k 1
  where = ld64 t k1
  k2 = add k 2
  len = ld64 t k2
  e = add off n
  if ugt e len
    ret 0
  end
  if ult e off
    ret 0
  end
  if eq n 0
    ret 1
  end
  w = phys pa n
  if eq kind 1
    a = add where off
    s = phys a n
    if ne wr 0
      for i 0 n
        x = ld8 w i
        st8 s i x
      end
    else
      for i 0 n
        x = ld8 s i
        st8 w i x
      end
    end
    ret 1
  end
  if eq kind 2
    r = call vfs_seek where off
    if lt r 0
      ret 0
    end
    if ne wr 0
      r = call vfs_write where w n
    else
      r = call vfs_read where w n
    end
    if ne r n
      ret 0
    end
    ret 1
  end
  ret 0
endfn

; n bytes between the source at off and the guest's memory at gpa. tog 1: into the guest. 0 when either side has no such range
fn hv_src_guest g:i64 id:i64 off:i64 gpa:i64 n:i64 tog:i64 -> i64 !hw
  done = 0
  while ult done n
    a = add gpa done
    pa = call hv_gpa g a
    if eq pa 0
      ret 0
    end
    po = and pa 0xfff
    c = sub 4096 po
    left = sub n done
    if ugt c left
      c = left
    end
    so = add off done
    wr = 1
    if ne tog 0
      wr = 0
    end
    ok = call hv_src_rw id so c pa wr
    if eq ok 0
      ret 0
    end
    done = add done c
  end
  ret 1
endfn
