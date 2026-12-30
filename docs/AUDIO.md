# NeOS audio (AU1-AU4)

All P-Type, in `kernel/PARTS` after the network stack. Tests: `python3 tests/test_audio.py` (boots QEMU with an Intel HDA
and then an AC'97 card, records the card to a WAV on the host and checks the sound) and `python3 tests/test_sounds.py` (the
music and the small sounds, in the whole image).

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
| `tools/mkmusic.py` | the glass music and the small sounds, made from maths alone (sums of sines shaped like tapped and bowed glass, a made-up hall); `--pack` writes `assets/audio/neos-sounds.bin` |
| `shell/sound.p` | hands a sound of the bank to the sound service and asks for it by its number; `snd_tick` in `shell/persist.p` picks up requests |
| `svc/cues.p` | in the sound service: unpacks a sound that was handed over and plays it |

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

Any source rate works (linear interpolation to the device rate). In the desktop image the mixer runs in the
sound service (`svc/sound.p`), whose own loop calls `mix_poll` every 20 ms while anything plays, so sound does not depend on
how long a frame of the desktop takes; when the desktop itself polled, a slow frame let the hardware overtake the writer and
the ring was heard again and again. If nothing polls for more than
about 140 ms the mixer skips ahead and counts an underrun (`mix_get 8`).

`mix_level` gives the loudest sample mixed since it was last asked (0 when muted). The shell asks once a tick and keeps the
square root of twice that, 0 to 256, in `SYS_SNDLVL`: the colours of the desktop follow it (docs/LOOK.md, Living colour).

## The sounds of NeOS

Fifteen sounds, all in D flat with pure (just) intervals, all built on one four-note call: A flat, D flat, F, E flat.

| number | name | length | what |
|---|---|---|---|
| 1 | `SND_STARTUP` | 6.5 s | deep swell from 0.0, the call at 1.20, 1.56, 1.92 and home at 2.50, a high answer at 3.30 and 3.70, tail |
| 2 | `SND_LOGIN` | 3.0 s | the first three notes of the call at 0.10, 0.32, 0.54, sparkle at 0.90 |
| 3 | `SND_LOGOUT` | 3.0 s | the call falling: 0.10, 0.34, 0.58, landing at 0.90 |
| 4 | `SND_SHUTDOWN` | 4.5 s | four falling notes from 0.10, the deep home note at 1.60, nearly silent by 3.5 |
| 5 | `SND_REBOOT` | 3.5 s | falls from 0.10, turns upward at 1.30 and is left open for start-up to answer |
| 6 to 15 | `SND_NOTIFY` `SND_DONE` `SND_QUESTION` `SND_WARNING` `SND_ERROR` `SND_CONNECT` `SND_DISCONNECT` `SND_TICK` `SND_MESSAGE` `SND_AGENT` | 0.45 to 1.8 s | the small sounds |

To play one from the shell or an app: `sys_set SYS_SNDCUE n`. It starts within a tick at the volume of S_SYSVOL; the last
request of a tick wins. Code that may touch hardware can call `snd_play n vol` (vol 0..256) and `snd_busy n` directly. One
of the five pieces that is still sounding is not started a second time, so two places may ask for the same moment; a small
sound starts again from its beginning. The sound card is brought up by the first request, or when the desktop first
shows. If nothing has asked for a sound by then, the log in piece plays there. The Audio Mixer's test button plays
`SND_NOTIFY`.

The bank is 0.6 MB in the asset pack (`A_SND`): 4-bit IMA ADPCM at 22.05 kHz, the five pieces in stereo, the small sounds
mono. The desktop hands a sound to the sound service the first time it is played ([SERVICES.md](SERVICES.md)), and there it
is unpacked to PCM (`SNDPCM`, `svc/cues.p`). `tools/mkmusic.py OUTDIR` writes the pieces at
full quality for listening, `--decode OUTDIR` what NeOS plays. After changing the music run `tools/mkmusic.py --pack` and
commit the bank. Test: `tests/test_sounds.py` boots the image with `sndtest`, which plays all fifteen in turn, records the
card and compares every one with the bank, left and right included.

## Boot chime

`audio_boot` runs right after the timer tests: it brings audio up, starts the chime without waiting, and does nothing when
there is no sound card. Kernel switches: `nochime` skips it, `audtest` runs the test instead.

QEMU: `-audiodev pa,id=a0 -device intel-hda -device hda-output,audiodev=a0` or `-device AC97,audiodev=a0`.

## Limits

- One output stream, stereo 16-bit; no capture, no HDMI/DisplayPort codecs, no jack detection (the first output pin that is
  not marked unconnected is used; headphone pins get the headphone enable bit).
- The ring position comes from LPIB (HDA) or CIV/PICB (AC'97), which real chips report with some jitter; the 140 ms lead covers it.
- Not tried on real hardware yet.
