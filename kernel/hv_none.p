; For images without the hypervisor (the desktop and the installer, for now): its two interrupt vectors lead nowhere there.
; kernel/hv.p has the real ones. Not in kernel/PARTS: tools/build-os.sh and tools/build-installer.sh put it in hv.p's place.
fn hv_vec_enter fa:i64 !hw
  call kst_inc 4
endfn

fn hv_vec_exit fa:i64 !hw
  call kst_inc 4
endfn

; system calls 48 to 53 (kernel/hvcall.p): there is no hypervisor here
fn hvc_call pid:i64 nr:i64 f:buf dat:buf -> i64
  ret -38
endfn
