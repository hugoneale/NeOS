# NeOS audio (AU1-AU4)

All P-Type, in `kernel/PARTS` after the network stack. Tests: `python3 tests/test_audio.py` (boots QEMU with an Intel HDA
and then an AC'97 card, records the card to a WAV on the host and checks the sound).

In the desktop's image the drivers and the mixer are a process of their own, `svc/sound.p`, loaded as a module when
there is a sound card ([SERVICES.md](SERVICES.md), section Sound; `tests/test_sound.py`, `tests/test_os_sound.py`).

| file | what |
|---|---|
| `kernel/hda.p` | Intel High Definition Audio: reset, codec found through the Immediate Command registers, widget walk (audio function group, output pin, optional mixer/selector, DAC), 44.1 kHz 16-bit stereo stream from a 32-entry BDL, DAC amp volume and mute |
| `kernel/ac97.p` | Intel AC'97: NAM mixer and NABM PCM-out box, variable rate (44.1 kHz when the codec accepts it), 32 descriptors, last-valid index kept moving so playback never stops |
| `kernel/mixer.p` | device choice (HDA first, then AC'97), 64 KiB looping DMA ring, 8-voice software mixer, master volume and mute |
| `kernel/chime.p` | the boot chime and `audio_boot` |
| `tools/mkchime.py` | packs `assets/audio/neos-boot-chime.wav` into the kernel as 44 KB of 4-bit IMA ADPCM at 22.05 kHz (correlation with the original 0.99) |
| `kernel/audtest.p` | the `audtest` boot test |

## Mixer API

```
k = call mix_init                       ; 0 none, 1 HDA, 2 AC'97 (safe to call twice)
v = call mix_play src frames rate ch vol ; src: address of s16 PCM (ch 1 or 2, interleaved); vol 0..256; -1 if 8 voices busy
call mix_set v 0 vol                     ; field 0 volume, 1 loop (1 = loop forever)
call mix_stop v          b = call mix_busy v          n = call mix_nbusy
call mix_master 0..100   call mix_mute 1|0            ; hardware amp, not software gain
call mix_poll                            ; keeps ~140 ms queued; wait_ticks, wait_lticks and the shell loop call it
call mix_drain                           ; block until every voice has been heard
call chime_play 256                      ; the boot chime on a voice
```

Any source rate works (linear interpolation to the device rate). The mixer is poll driven like the network stack: if
nothing calls `mix_poll` for more than about 140 ms the hardware overtakes the writer, the mixer skips ahead and counts an
underrun (`mix_get 8`). Interrupt-driven refill comes with the multi-core and user-space work.

## Boot chime

`audio_boot` runs right after the timer tests: it brings audio up, starts the chime without waiting, and does nothing when
there is no sound card. Kernel switches: `nochime` skips it, `audtest` runs the test instead.

QEMU: `-audiodev pa,id=a0 -device intel-hda -device hda-output,audiodev=a0` or `-device AC97,audiodev=a0`.

## Limits

- One output stream, stereo 16-bit; no capture, no HDMI/DisplayPort codecs, no jack detection (the first output pin that is
  not marked unconnected is used; headphone pins get the headphone enable bit).
- The ring position comes from LPIB (HDA) or CIV/PICB (AC'97), which real chips report with some jitter; the 140 ms lead covers it.
- Not tried on real hardware yet.
