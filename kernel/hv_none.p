; For images without the hypervisor (the desktop and the installer, for now): its two interrupt vectors lead nowhere there.
; kernel/hv.p has the real ones. Not in kernel/PARTS: tools/build-os.sh and tools/build-installer.sh put it in hv.p's place.
fn hv_vec_enter fa:i64 !hw
  call kst_inc 4
endfn

fn hv_vec_exit fa:i64 !hw
  call kst_inc 4
endfn
