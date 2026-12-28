# brim_mplayer: MPlayer 1.5 for IRIX 6.5

[MPlayer](https://mplayerhq.hu/) 1.5, the movie player, and MEncoder,
its encoder, for IRIX 6.5.30. They play and convert most formats of
audio and video (AVI, MPEG, MP4 and QuickTime, Matroska and WebM, FLV,
Ogg...) with the decoders of FFmpeg: H.264, MPEG-1/2/4, VP3 to VP9,
Theora, MP3, AAC, AC-3, Vorbis, Opus, FLAC and many others. The sound
goes to the IRIX Audio Library, the picture to OpenGL or to X11.
Subtitles and the on-screen display are drawn with libass, FreeType
and fontconfig.

The release notes, [brim_mplayer.txt](brim_mplayer.txt), give every
detail: installation, configure line, patch, tests and speed. This page
explains how the port was made, and why.

## Playing

```
mplayer movie.mkv            # OpenGL on the VPro, any window size
mplayer -fs movie.mp4        # full screen
mplayer -vo x11 movie.avi    # X11 with shared memory, at the movie's size
```

Or drop a movie on the MPlayer icon, in the Applications and
MediaTools pages of the Icon Catalog.

On an Octane (R12000 400 MHz, VPro V6), an MPEG-4 file decodes at 27
frames/s in 720x576 and at 16 frames/s in 1280x720: PAL plays in real
time, HD does not.

## How it was made

MPlayer 1.5 comes with its own snapshot of FFmpeg 4.4. Both were built
together on the Octane, against the libraries of the Brimwares and the
X11, OpenGL and Audio libraries of IRIX, with nothing of Nekoware.

1. **The IRIX tools.** configure expects GNU tools, and checks linker
   options that ld32 accepts without complaint, even when it does not
   know them. The patch fixes both.
2. **The IRIX printf.** It crashes on `%zu`, and its `snprintf` returns
   -1 when it measures a string. MPlayer and FFmpeg use both, so they
   get a C99 version of their own (see the patch).
3. **Checked against FFmpeg.** The decoders were compared frame by
   frame with the checksums of the FFmpeg test suite (see the tests).
4. **On the screen.** The OpenGL and X11 outputs were tried on the VPro
   V6, and OpenGL was kept as the default.

1.5-1 was released on December 23.

## The choices

- **GCC 4.7, not MIPSpro.** MIPSpro 7.4 compiles some C99 designated
  initializers wrongly (arrays of structures with gaps), and FFmpeg
  uses them everywhere (see `tools/mipspro/README`).
- **The FFmpeg of MPlayer, built in.** FFmpeg is linked into `mplayer`
  and `mencoder`. No FFmpeg shared library is installed.
- **Tuned for the processor.** configure takes `-O3 -ffast-math` for
  gcc. The patch adds `-mips4 -mtune=` with the processor that `hinv`
  reports (`r12000` here). FFmpeg has no MIPS IV assembly code: its
  MIPS code is for MSA and Loongson. Its C code uses the 64-bit
  registers that n32 gives.
- **OpenGL by default.** With no `-vo`, MPlayer takes `-vo gl`. On the
  VPro, the graphics board scales the picture, and the processor
  converts YUV to RGB. The VPro reports a maximum texture size of 512,
  but it takes the 1024x512 and 1024x1024 textures of 640x272 and
  720x576 movies. No `mplayer.conf` is installed.
- **Not built:** the GTK interface, DVD and Blu-ray, audio CD, the
  binary codecs of Windows (x86 only), SDL, LIRC, Samba, and https:
  MPlayer takes GnuTLS for it, and its OpenSSL support is off, as not
  compatible with the GPL. MEncoder has the encoders of FFmpeg,
  without x264 or LAME.

## The patch

`MPlayer-1.5-irix.patch`:

| Area | What it does |
|---|---|
| configure | The IRIX tools: `grep -q` (the IRIX grep has no `-q`), `rev` (not in IRIX), no thin archives (ld32 cannot read them). The `-mtune` of `hinv`. 64-bit registers for n32 (`HAVE_FAST_64BIT`). No fast `clz`, which MIPS IV lacks. No checks of Windows linker options: ld32 ignores options it does not know, so those checks passed. No `-rdynamic`. |
| The IRIX printf | `osdep/irix_printf.c` (new): the IRIX `snprintf` and `vsnprintf` crash on `%zu`, `%td` and `%jd`, and return -1 for a size of 0. MPlayer and FFmpeg call a version that rewrites the sizes and calls the C99 `_xpg5_vsnprintf`. Without it, the suboptions of `-lavdopts` were not found. |
| `INFINITY`, `NAN` | `osdep/irix_gcc.h`: those of gcc. The IRIX `<math.h>` gives them to MIPSpro's c99 only. |
| SGI images | gcc defines `sgi` to 1 on IRIX, and the demuxer of SGI images was named `1_pipe`. |
| Sound | `ao_sgi.c`: the sample rate of the audio device is set back when MPlayer stops. Channel counts other than 1, 2 and 4 are played as 2, as the Audio Library of the Octane takes only 1, 2 or 4. The messages of each pause and seek are shown with `-v` only. |
| X11 | `vo_x11.c`: `XShmGetEventBase` is in the IRIX libXext, but not in its `XShm.h`. |
| Big-endian | `mplayer.c`, `command.c`: the FourCC printed by `-identify` was backwards (`4PMF` for `FMP4`). |

The build also sets `_XPG=1`: the IRIX `sh` runs `$( )` only with it,
and the version scripts of MPlayer and FFmpeg use it.

## Tests

MPlayer has no test suite of its own. The build script decodes 8
samples of the FFmpeg test suite (FATE) with `mplayer`, and compares
each frame with the checksums of FFmpeg (`fatecheck.pl`):

| Sample | Decoder | Frames |
|---|---|---:|
| `BA1_Sony_D.jsv` | H.264 CAVLC | 17/17 |
| `CABA1_SVA_B.264` | H.264 CABAC | 17/17 |
| `FRExt1_Panasonic.avc` | H.264 high profile | 8/8 |
| `vp80-00-comprehensive-001.ivf` | VP8 | 29/29 |
| `t.mpg` | MPEG-2 | 349/349 |
| `mpg4.avi` | MS MPEG-4 v1 | 50/50 |
| `vp31.avi` | VP3 | 114/114 |
| `Vertical400kbit.sorenson3.mov` | Sorenson 3 | 180/180 |

Every frame is identical to those of FFmpeg. On the screen of the
Octane, the `gl`, `gl_tiled` and `x11` outputs were tried, with sound.
A movie encoded by MEncoder to MPEG-4 plays again in MPlayer.

## Known issues

- High definition does not play in real time on an R12000 at 400 MHz.
- With `-channels 6`, only the two front channels are played.
- Double-clicking the MPlayer icon alone does nothing visible: give it
  a movie. The desktop still opens `.avi`, `.mov` and `.mpg` files with
  the IRIX movie player.
- VP3 needs `-noslices` for frames identical to FFmpeg's (the default
  output looks the same).

## Rebuilding

On IRIX 6.5.30 with brim_gcc and the Brimwares (bash, gmake, xz; the
libraries listed in the release notes), from the root of this
repository, with the FATE samples in `dl/fate`:

```
sh pkg/brim_mplayer/build.sh         # build, check the decoders, install into stage/brim_mplayer
CHECK=1 sh pkg/brim_mplayer/build.sh # the same, with the decoding speed of the samples
sh tools/mkdist.sh brim_mplayer      # check the stage, make the tardist
```

The full build takes several hours on an Octane.

## License

MPlayer and the FFmpeg in it are under the GNU GPL, version 2 or later.
