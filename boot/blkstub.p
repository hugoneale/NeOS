; The standalone NeBoot (tools/build-boot.sh) has no kernel under it: no block layer, only ATA PIO.
fn dsk_blk_ok -> i64 !hw
  ret 0
endfn

fn dsk_usb_ok -> i64 !hw
  ret 0
endfn

fn dsk_blk_rw wr:i64 lba:i64 n:i64 b:buf -> i64 !hw
  ret -1
endfn

fn dsk_flush !hw
  call pio_flush
endfn

fn acpi_off !hw
endfn

; sleep needs the kernel underneath (boot/os.p)
fn os_sleep !hw
endfn

fn sleep_asked -> i64
  ret 0
endfn

fn pc_reset !hw
  outb 0x64 0xfe
endfn

; one thread, no interrupts: nothing to lock
fn irq_save -> i64 !hw
  ret 0
endfn

fn irq_restore f:i64 !hw
endfn

fn dsk_sync !hw
  call pio_flush
endfn

fn vol_forget !hw
endfn

; no TPM without the kernel (kernel/tpm.p)
const TPH_MARK 32
const TPH_ASK 34
const TPH_UNI 36
fn tpm_ready -> i64 !hw
  ret 0
endfn

fn tpm_seal sec:buf -> i64 !hw
  ret 0
endfn

fn tpm_unseal sec:buf -> i64 !hw
  ret 0
endfn

fn tpm_close !hw
endfn

fn tpm_shut -> i64
  ret 0
endfn

; the RAM drive ends with DISK here (boot/ramfar.p has the rest)
fn ram_far o:i64 b:buf wr:i64 -> i64 !hw
  ret 0
endfn
