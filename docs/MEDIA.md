# Sound and film files

What NeOS can read of the files music and films come in. All P-Type, whole numbers only, in `media/`. Tests:
`python3 tests/test_sound_files.py`, `python3 tests/test_film_files.py` and `python3 tests/test_h264.py` (the decoders compiled for Linux,
against files ffmpeg writes and what ffmpeg makes of them).

## Sound

| file | what |
|---|---|
| `media/snd.p` | the one way in for every kind of sound file, names and covers, folding many channels to two, and WAV |
| `media/flac.p` | FLAC |
| `media/mp3.p`, `media/mp3tab.p` | MPEG audio: MP3, and layers 1 and 2 (the sound of MPEG films). The tables are written by `tools/gen_mp3tab.py` |
| `media/vorbis.p`, `media/vorbistab.p` | Ogg Vorbis. The table is written by `tools/gen_vorbistab.py` |
| `media/aac.p`, `media/aactab.p` | AAC. The tables are written by `tools/gen_aactab.py` |
| `media/mp4.p` | the MP4 file (`.m4a`, `.mp4`, `.mov`) both sound and films lie in: its tracks, and where each piece is and when it is due |

| kind | reads | how close |
|---|---|---|
| WAV | 8, 16, 24 and 32 bits, floating point of 32 and 64 bits, A-law, mu-law; 1 to 8 channels | bit for bit |
| FLAC | every kind of block, 4 to 32 bits, 1 to 8 channels, any block size; the checksum of every block is checked | bit for bit |
| MP3 | MPEG-1, MPEG-2 and MPEG-2.5 at every rate and bitrate, constant or changing, joint stereo; as long as before packing (the encoder's note of the silence it added is read) | within 1 of 65536 of ffmpeg |
| MPEG audio layers 1 and 2 | every bitrate and rate | within 1 of 65536 of ffmpeg |
| Ogg Vorbis | everything in Vorbis I but floor type 0 (the encoders of 2000); 1 to 8 channels; the sound of an Ogg file that also holds pictures | within 1 of 65536 of ffmpeg (2 at the highest quality) |
| AAC in an MP4 file (`.m4a`, `.m4b`) | AAC-LC at every rate, 1 to 6 channels, all its tools; as long as before packing | within 1 of 65536 of ffmpeg, but for noise bands, which each decoder fills with its own chance numbers |

Names (title, artist, album) are read from ID3 tags of versions 1, 2.2, 2.3 and 2.4, Vorbis comments and the INFO list of a WAV, in any
script, and come out as UTF-8. A cover picture is found in ID3 tags and in FLAC: where its bytes lie in the file, for `apps/pic.p`.

### Using it

A file is never held whole. The program brings one function, `snd_pull off -> n`, which puts up to 128 KiB of the file from `off` into
`SNIN`; the decoders ask for bytes by their place and the window follows.

```
k = snd_open(size)        ; 0: not a sound file this reads. Else SK_WAV, SK_FLAC, SK_MP3, SK_OGG
sn_get(SN_RATE)           ; frames a second          sn_get(SN_CHN)     1 or 2: what comes out
sn_get(SN_TOTAL)          ; frames in all, 0 unknown sn_get(SN_SRCCH)  channels in the file
SNTAG                     ; title, artist, album: 128 bytes each, ended by a zero
sn_get(SN_ART), sn_get(SN_ARTN)   ; the cover picture's place and size in the file, 0 when there is none
n = snd_next()            ; the next n frames are in SNPCM, 16 bits, left and right in turn; 0 at the end
at = snd_seek(frame)      ; go on from here; the answer is where it really is, at or before the wish
```

The output is what the mixer takes (`mix_play`, [AUDIO.md](AUDIO.md)): 16 bits, one or two channels, any rate. More than two channels
are folded: front left and right as they are, the centre and the surrounds at 0.7, the deep bass left out.

`snd_seek` lands on the block that holds the frame: exactly for WAV, within one block for FLAC (4096 frames as most files are written) and
Vorbis (at most 4096), and within one frame of 1152 for MP3 at a constant bitrate. For MP3 with a changing bitrate the place is worked out
from the encoder's table of a hundred places and is a guess to about a hundredth of the file; what is heard is right either way.

On one core of the build machine a three-minute song decodes in well under a second in every format.

### Damage

A damaged or hostile file ends in silence or in "not a sound file", never in a fault or an endless loop: every read is bounded by the
file, every loop by what a file may say, and every table by its size. `tests/test_sound_files.py` feeds the decoders 800 files with bytes
flipped, cut short or overwritten, with and without a jump to the middle.

### Limits

- Not read yet: the AAC of very low rates (HE-AAC plays at half its rate, without the top), AAC outside an MP4 file, ALAC, Opus, WMA, AIFF, ADPCM in WAV, the cover of an Ogg file, free-format MP3 has no test (no encoder
  writes it here), and neither has MPEG layer 1 or intensity stereo in MP3, for the same reason.
- 16 bits come out whatever the file holds: 24-bit files are cut to their top 16 bits, without dither.
- Vorbis keeps its tables in fixed room: 256 code books, about half a million code-tree nodes and vector values. Every file tried fits many
  times over; one that does not is refused.

## Film

| file | what |
|---|---|
| `media/film.p` | the one way in for both kinds of film |
| `media/h264.p` | H.264: the settings, the pictures that are kept and their order, the slices |
| `media/h264mb.p` | H.264: reading the blocks, both codes, and the vectors |
| `media/h264px.p` | H.264: the dots. Blocks guessed from their neighbours or fetched from other pictures, the values left over, the edge filter |
| `media/h264tab.p` | its tables, written by `tools/gen_h264tab.py` |
| `media/mpg.p`, `media/mpgtab.p` | MPEG-1 video, alone or with its sound in a program stream. The tables are written by `tools/gen_mpgtab.py` |

| kind | reads | how close |
|---|---|---|
| H.264 in an MP4 file (`.mp4`, `.m4v`, `.mov`) | Baseline, Main and High with 8 bits and 4:2:0, whole pictures: both codes, all blocks and vectors, pictures from both sides, weights, up to 16 kept pictures (5 at 1920 x 1080, 13 at 1280 x 720), 8 x 8 blocks, a film's own quantiser weights, slices, up to 1920 x 1088; sound in AAC | **the same as ffmpeg's in every dot**; sound as above |
| MPEG-1 film (`.mpg`, `.mpeg`, the `.dat` of a Video CD, MPEG-1 packed as a DVD packs it) | all three kinds of picture, whole and half dot movement, a film's own block weights, any size up to 1280 x 720, every picture rate; sound in layers 1 to 3 through `media/mp3.p` | pictures within 4 of 256 of ffmpeg's and 0.02 on average (8 after six seconds without a picture that stands alone); sound within 1 of 65536 |
| MPEG-1 pictures alone (`.m1v`, `.mpv`) | the same, silent | the same |

A program goes through `media/film.p`; the calls of `media/mpg.p` below it are the same with `mpg_` in front:

```
k = film_open size        0: not a film this reads. Then mv_get of MV_W, MV_H, MV_DW, MV_DH, MV_FPSN / MV_FPSD, MV_MS, MV_SND as below
r = film_frame            1: the next picture is ready, due at film_due() ms; 0: the end
n = film_snd_next         the next n frames of sound wait in SNPCM; the first sounds at MV_AT0 ms
film_show ow oh smooth    the ready picture at ow x oh into MVPIX
t = film_seek ms          go there: the picture that stands on the screen at ms (MPEG-1: one a little before)
film_fast how             for a machine that is too slow: 1 leaves out pictures nothing leans on, 2 also the edge filter, 0 neither
```

An MP4 file keeps its sound as it is, so while `mv_get(MV_DIRECT)` is 1 the program's `snd_pull` brings the file's own bytes.

```
mpg_pull off w -> n       the program brings this: up to 131072 bytes of the file from off into window w of MVIN
snd_pull off              the program's own is   ret mpg_snd_pull(off)   so that the film's sound is heard as a sound file
k = mpg_open size         0: not a film this reads. Then mv_get of MV_W, MV_H, MV_DW, MV_DH (the shape on square dots),
                          MV_FPSN / MV_FPSD, MV_MS (how long), MV_SND (0: silent), and sn_get of SN_RATE, SN_CHN
r = mpg_frame             1: the next picture is ready, due at MV_T0 + (MV_NUM - 1) * 1000 * MV_FPSD / MV_FPSN ms
n = mpg_snd_next          the next n frames of sound wait in SNPCM; the first sounds at MV_AT0 ms
mpg_show ow oh smooth     the ready picture at ow x oh into MVPIX: rows of 640, 0xRRGGBB, as d_pic_put takes them
t = mpg_seek ms           go there: the first picture from the last place pictures can start, about half a second before ms
```

A player shows a picture when `MV_AT0` plus the sound it has played reaches the time the picture is due; in a silent film, by the clock.
After `mpg_seek` the picture's time is exact where the film says its times (a program stream) and the sound starts within 3 ms of where
`MV_AT0` says; in pictures alone, which carry no times, the time is reckoned from the place in the file and can be half a second out.

It is quick: 352 x 288 at about 1300 pictures a second on the machine the tests run on, compiled for Linux; not yet timed inside NeOS.
`tests/test_film_files.py` holds 41 checks: 19 kinds of film against ffmpeg, files that must be refused, 21 places in the middle of
three films, the picture at seven sizes, and 400 damaged films, none of which may end in a fault or an endless loop.

`tests/test_h264.py` compares every dot with ffmpeg: 25 kinds of film, 200 films x264 makes with settings picked at random, and 400
streams written at random by `tests/h264_gen.py` for what x264 never makes (pictures kept for long, lists and weights by hand, gaps in
the numbering, blocks stored as they are). Then the times, going to a place, the sound, kinds that must be refused, and 400 damaged
films. ffmpeg works with one thread there: with more, its own pictures of some of the random streams change from run to run. The
standard's official films (ITU-T H.264.1) could not be fetched where this was built, and have not been tried.

On the machine the tests run on, one core at 2.1 GHz, compiled for Linux, with noisy moving pictures: 640 x 360 at about 200 pictures a
second, 1280 x 720 at 46 (97 with `film_fast(1)`), 1920 x 1080 at 21 (51). So 720p plays there with room, and 1080p only by leaving
pictures out.

### Limits

- H.264: films made of two fields (interlaced), 10 bits, 4:2:2 and 4:4:4 are refused, and so is a film that changes its size half way.
  Only MP4 files: no `.mkv`, `.avi` or `.ts`, and none cut into fragments for streaming. The parts of Baseline nobody uses (slice groups,
  slices out of order, spare slices) are not read.
- H.264 and AAC may still be under patents in some countries: whoever sells or ships NeOS there has to look into it.
- Not read yet: H.265, AV1, VP9 (WebM), MPEG-2 video (DVD, refused cleanly), MPEG-4 part 2, Motion JPEG.
- MPEG-1 pictures larger than 1280 x 720 are refused (three pictures are kept at once, in fixed room).
- A film's sound other than AAC in MP4 and MPEG audio in MPEG-1 (AC-3 on DVDs) is not heard; the film plays silent.
- Scaling takes the nearest dot, or blends brightness between four dots with colour from the nearest; nothing finer.

## The three apps

Music (`pkg/music`, app 72), Video (`pkg/video`, 73) and Recorder (`pkg/recorder`, 74) are app folders (docs/APPS.md). What they
share is `media/play.p`:

| | |
|---|---|
| `md_src(win, ino, film)`, `md_mine(win)` | the decoders hold one file at a time; the window that chose it owns it, and another window's app sees that it no longer does |
| `md_out_open(rate, ch)` | a stream of sound: 1 when it is heard through the sound service, 0 when there is none and the clock stands in, so that a film still runs |
| `md_out_poll`, `md_out_room`, `md_out_write(pcm, f0, n)` | once a turn: how much fits (up to a second ahead), and write that much |
| `md_out_heard`, `md_out_idle` | how many frames have been heard: the clock that a song's place and a film's pictures go by |
| `md_out_pause`, `md_out_vol(0..100)`, `md_out_flush`, `md_out_close` | |
| `md_rec_open(ch)`, `md_rec_take(dst, most)`, `md_rec_close` | the input; in the simulator a tone of 440 Hz stands in for the microphone |

Inside the desktop (the simulator) there is no sound service and the clock is the stream. A program gets `media/playprog.p` on top
(`prog` in app.txt), which reaches the service over `/run/sound`; that needs the right `sn`.

Video hands each picture to the desktop's sheet of pictures (`pix_new`, `pix_touch`, `pix_draw` in `apps/viewer.p`, right `px`) at
the film's own size, at most 640 x 480, and the desktop paints it larger. A picture is many requests of a program to the desktop,
so it goes over a few rows at a time and the sound is fed in between; when pictures are left out turn after turn they go over at
half and then a quarter of the size, and `film_fast` spares the work on H.264 pictures nothing leans on. Opening reads 128 KiB of the film through the desktop, which is the wait before the first picture.

A program gets all its memory when it starts, used or not: Video 57 MB (most of it the pictures H.264 keeps), Music 27, Recorder 23. The
system itself takes about 390 MB, so a machine with 512 MB runs any one of them but not all three beside many other windows; the one that
does not fit says that it stopped because of an error. Giving out memory only as it is touched would end that and belongs to the kernel.
A film of 1 MB or more is kept on the drive, and a program reads it 4 KB a request (docs/APPS.md, "Music, films and photos"): until a
request carries more, such a film is read too slowly to play at its full rate.

`python3 tests/test_media_apps.py` runs the three in the simulator (47 checks: lists, playing, seeking, the picture on the screen
against ffmpeg's, recording and deleting). `python3 tests/test_media_image.py` boots the image under QEMU with a sound card whose
output goes to a file and whose microphone is fed from one, and checks that Recorder returns what the microphone was given, Music
plays its MP3 and Video shows an MPEG-1 and an MP4 film and plays all their sound. It needs ffmpeg and QEMU's SDL audio; an emulator without hardware
help is about fifty times slower than a real machine, so there the film shows about a picture a second. Films cannot yet be brought
into a booted system from outside: the test writes its files with small apps made for it.

## NeoMedia

![The first page of NeoMedia](img/neomedia-home.png)

The shell of the mode Films and music ([MODES.md](MODES.md)): every film, show and song of this PC on the whole screen, for the keys, a
mouse or a controller. It is the program `pkg/modemedia` (app 241). Nothing it does leaves the PC, and it never changes a file of yours.

| Page | |
|---|---|
| Home | what you have begun and where you stopped, the new films, albums to go on with |
| Films | all by title, or only those not watched, your own videos, and those kept for later |
| Shows | each show once; its page has the seasons, and Play goes on with the episode that is next |
| Music | albums, songs, artists, what you love, and recordings |
| Settings | the folders to look in, whether written words are shown, a dark room or as the desktop is, where its notes are kept |
| A film | its picture, length and size, Play from where you stopped or from the start, Keep for later, its chapters |
| A film that plays | the picture alone; any key brings its controls, which go again after three seconds |
| A song that plays | its cover, the next songs, shuffle, repeat, love; after a minute without a key only the cover, the names and the line stay |

| | Keys | Controller |
|---|---|---|
| About | arrows | the cross or the left stick |
| Choose | Enter | A |
| Back | Esc | B |
| More about it, or love a song | Space | X |
| Another page; the next or the last one of what plays | Tab | the two shoulder buttons |
| Search | begin to write | Y |
| In a film: rest | Space | A |
| In a film: ten seconds back or on | left, right | the same |
| In a film: chapters, written words, a sleep timer | M | X |
| In a film: written words on or off, louder and softer | S, + and - | |

### How a folder becomes a library

`media/medlib.p` looks through Videos and Music, or the folders chosen in Settings, a little in every turn of the program, so the screen
never waits. It is looked at again each time the shell opens, and with "Look again".

- **Films and shows** go by the names of their files (`media/medname.p`): `The Glass Harbour (2021).mp4` is a film,
  `Harbour Lights/S01E02 Fog.mp4` an episode, `VID_20240612_181500.mp4` your own video. What only says how a file was made (1080p, x264) is
  left out of the title.
- **Songs** go by their tags (`media/medtag.p`: ID3, Vorbis comments, MP4), and by their names and folders when they have none.
- **Pictures**: one beside a film with its name, `poster.jpg`, `cover.jpg` or `folder.jpg` in its folder, or the one inside a song. With none
  the card is drawn with its title.
- **Written words**: a `.srt` or `.vtt` file beside the film with its name (`media/subs.p`). **Chapters**: those of an MP4 file.

### What it keeps

Text in `Documents/Media`, to be read and changed with any editor:

| | |
|---|---|
| `watched.txt` | a line for each thing: how far in seconds, its length, how often to the end, when last, loved 1 and kept for later 2, its path. A file that was moved is found again by its name and size |
| `folders.txt` | the folders to look in, when they are not Videos and Music |
| `settings.txt` | five numbers: light as the desktop, written words, how loud, shuffle, and repeat |

### How it is made

Its pages say what is on them and Lattice ([LATTICE.md](LATTICE.md)) finds the places, so the same page fits 1280 x 720 and 1920 x 1080
(`e_view.p`); `f_paint.p` draws each kind of element, `g_hand.p` has the lists and every key. Covers come in one at a time and stay in the
desktop's sheet of pictures while there is room (`d_cover.p`); forty are kept. A film's picture is at most 640 x 480 dots, shown larger.

In another mode a song goes on, and a film waits where it was. When the shell is let go the song ends.

Not built: playlists, a picture taken from a film that has none, sharper films on the whole screen, and anything from the
internet (posters, descriptions, an account elsewhere).

`python3 tests/test_neomedia.py` goes through all of it in the simulator with a library made for it (`tests/medialib.py`);
`python3 tests/test_os_neomedia.py` brings that library into the booted system on a USB stick and plays from it. It has not been tried with a
real controller or on a real PC. The parts have tests of their own: `test_media_names.py`, `test_media_tags.py`, `test_media_subs.py`,
`test_media_library.py`.
