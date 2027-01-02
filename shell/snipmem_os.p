; shell/snipmem_os.p: the memory of the screenshot tool in the full image: 32 MB, taken from the frame allocator the first time a
; person presses Print Screen and kept (kernel/LATE). 0 when there is not that much
static SNA 33177600
fn sna_room -> i64 !hw
  r = call late_try LATE_SNA LATE_SNA_BYTES
  ret r
endfn
