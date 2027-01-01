# brim_ioquake3: ioquake3 for IRIX 6.5

[ioquake3](https://ioquake3.org/), the maintained engine of Quake III
Arena, built with MIPSpro 7.4.4m for IRIX 6.5.30: the game client
`ioquake3`, the dedicated server `ioq3ded` and native game modules.
The source is ioquake3 git 52088b9 (November 4 2026), shown as
1.36_irix. Since 1.36_irix-6 the renderer, the sound mixer and the
settings for the O2 come from another IRIX port of ioquake3, by
[mzryz](https://github.com/mzryz/ioq3) (branch `o2`).

The game data is not included. You need `pak0.pk3` from the Quake III
Arena CD, and `pak1.pk3` to `pak8.pk3` from the 1.32 point release
([patch data](https://ioquake3.org/extras/patch-data/)).

The release notes, [brim_ioquake3.txt](brim_ioquake3.txt), give every
detail: installation, patches, tests and dependencies. This page
explains how the port was made, and why.

## Playing it

Put the pk3 files in `/usr/brimbelle/share/ioquake3/baseq3` (as root,
for every user), next to the native game modules, then run `ioquake3`,
or open it from the Games page of the Icon Catalog. Do not put them in
the directories of a user (`~/.q3a/baseq3`, or the XDG directories
`~/.config/Quake3`, `~/.local/share/Quake3` and `~/.local/state/Quake3`
that this ioquake3 uses when there is no `~/.q3a`): the engine looks for
the game modules there first, and every pak but `pak5.pk3` holds the
QVMs of the game, which then hide the native modules. For a game of your
own against bots, start it with `ioquake3 +set sv_pure 0` (see the
native modules below).

On an Octane R12000 400 MHz with a VPro V6, `timedemo four` gives:

| Display | 1.36_irix-5 | 1.36_irix-6 |
|---|---:|---:|
| 640x480 window | 32.7 | 42.1 |
| Fullscreen, 640x480 scaled to 1280x1024 | 27.4 | 38.1 |
| Fullscreen, 800x600 scaled | 23.9 | 31.5 |
| Fullscreen, 1280x1024 | 20.8 | 22.1 |

On an O2, the game starts with lighter settings of its own (see
below). The release notes list the new settings of 1.36_irix-6.
`r_copyFrame 1`, the default, copies each picture to the screen without
waiting for the monitor (a little tearing may show), except in a
fullscreen at the size of the screen; `r_copyFrame 0` always waits.

## How it was made

1. **The server first.** `ioq3ded` needs no graphics: it was the first
   target, and ran a game on q3dm17 with bots, with the bytecode (QVM)
   interpreted.
2. **SDL2.** Nekoware has only SDL 1.2. SDL 2.32.8 was ported for the
   game: X11 and GLX video, and a new `irix` audio driver on the IRIX
   audio library. It became the [brim_sdl2](../brim_sdl2/) package,
   which the game now uses.
3. **The client.** The OpenGL 1 renderer is linked in; the OpenGL 2
   renderer needs GLSL shaders, which the VPro does not have.
4. **At the console.** The first games on the Octane showed what the
   VPro needed: the right visual, a fullscreen mode without changing
   the screen resolution, and the sky drawn in front of the far plane
   (see the patches).
5. **Speed.** On a benchmark (ioq3ded, q3dm17, 8 bots), the
   interpreted QVM took 47.5 s of CPU, the native modules 16.7 s. The
   start of ioq3ded went from 4.6 s to 1.5 s. `-O3` gained nothing, and
   MIPSpro then miscompiles the `inffast.c` of zlib (`gmake check`
   detects it), so the game stays at `-O2`. Inter-procedural
   optimization (IPA) saved 10% on the server; it was not kept as the
   default.
6. **The port of mzryz.** Another IRIX port of ioquake3 appeared in
   December 2026, tuned on an Octane V12 and on an O2, with its own X11
   and audio code. 1.36_irix-6 takes its renderer, mixer and O2
   settings, keeps SDL2 for the display and the sound, and measures
   each setting on the V6 (see the release notes).

## The choices

- **MIPSpro, not gcc**, as for every C program of the Brimwares.
- **No CMake.** The ioquake3 build needs CMake 3.25, which IRIX does
  not have: `Makefile.irix` takes its source lists from
  `cmake/*.cmake`.
- **Native game modules by default.** There is no MIPS compiler for
  the QVM bytecode, and the interpreter takes most of the CPU time. On
  IRIX, `vm_game`, `vm_cgame` and `vm_ui` default to 0: the engine
  loads `qagame.so`, `cgame.so` and `ui.so` of the package, unless a
  QVM of the same name comes first in the search path (the directories
  of the user and their pk3 files are searched before the directory of
  the package). A pure
  server (`sv_pure 1`, the default) makes its clients use its own QVMs,
  hence `sv_pure 0` for a local game. Mods keep their QVMs.
- **The modules export two symbols.** IRIX rld binds the symbols of a
  module to those of the executable first: the game's `g_gametype`
  overwrote the engine's. The modules export only `vmMain` and
  `dllEntry`.
- **The bundled libraries.** zlib, libjpeg, Ogg, Vorbis and Opus of
  ioquake3 are linked in. libcurl (brim_curl) is loaded only for HTTP
  downloads. No OpenAL, no Mumble.
- **NaN in the codecs.** Ogg, Vorbis, Opus and opusfile are compiled
  with `-OPT:IEEE_NaN_inf=ON`, as brim_libvorbis and brim_opus are.
  Without it MIPSpro does not compare with NaN as IEEE 754 says, and a
  decoder of a damaged stream (a downloaded pk3, VoIP) has to see its
  NaN.
- **The errno of the thread.** The client is linked with libpthread
  (through SDL): every file is compiled with `-D_SGI_MP_SOURCE`, as
  brim_sdl2 is.
- **Not built:** Team Arena (missionpack).

## The patches

All are in `ioq3-52088b9-irix.patch`:

| Where | What it does |
|---|---|
| `Makefile.irix` (new) | The build with MIPSpro `c99 -O2`: client, server, native modules, and `pk3check`, a zlib test on the game data. The codecs with `-OPT:IEEE_NaN_inf=ON`. |
| renderers: `tr_cmds.c`, `tr_local.h`, `tr_backend.c` | Render commands are aligned for their `double` members: SIGBUS in n32, where pointers are 4 bytes. |
| `renderergl1/tr_sky.c` | The VPro rejects the sky and sun drawn exactly at the far plane in about half the frames (a "hall of mirrors"): they are drawn just in front of it. |
| `sdl/sdl_glimp.c` | The 15-bit visual, the only one with depth and double buffering at 24-bit depth on a VPro; fullscreen scaled to the screen by texture tiles, as Xsgi cannot change the resolution; the usual 4:3, 5:4, 16:9 and 16:10 sizes, as Xsgi lists only the current one; `r_dither`; frames left over from the desktop cleared. |
| `qcommon/common.c`, `msg.c`, `ioapi.c` | A faster start: Huffman tables built once and copied; a buffered stream for `unzip.c`, as the IRIX stdio drops its buffer on every `fseek`. |
| `qcommon/vm.c` | Native modules by default on IRIX. |
| `client/cl_http_curl.c` | libcurl loaded by its full path, `libcurl.so.5`. |
| `sys/sys_unix.c` | IRIX has neither `setenv` nor `unsetenv`: `putenv`. |
| `thirdparty/jpeg-9f/jconfig.h` | `INLINE` for MIPSpro. |
| `renderergl1`, `irix/worker.c` (from mzryz) | The renderer of the port of mzryz: backs left out, packed pictures, pre-lit walls, anti-aliased edges, a render thread (`r_smp`). |
| `client/snd_*.c` (from mzryz) | Left and right mixed in one go (`s_fastMix`). |
| `client/snd_dma.c`, `snd_mix.c` | The sound mixed ahead only as far as the last frames need (`s_mixAheadMin`); the paint buffer aligned for the 64-bit adds of the mixer. |
| `qcommon/vm_interpreted.c`, `unzip.c` (from mzryz) | The float operations of the bytecode through a union, as MIPSpro misreads them through pointer casts; no CRC for the stored files of a pk3 (the music). |
| `sys/sys_unix.c`, `qcommon/common.c`, `client/cl_main.c` | The O2 settings: CRIME graphics found with `getinvent`; `com_o2Defaults`. |
| `sdl/sdl_glimp.c` | `r_copyFrame` (on by default), and the render thread, through SDL. |
| `renderergl1/tr_init.c` | The depth cleared within the view (`r_clearOrder 1`): 14% faster than the setting of mzryz at 1280x1024. |

The desktop icons (a red badge for `ioquake3`, a white one for
`ioq3ded`) are drawn from `misc/quake3.svg` by `mkfti.pl`, which cuts
the logo into the convex polygons that the IRIX icon format needs.

## Tests

`CHECK=1 build.sh` runs two tests on the game data:

- `pk3check` inflates the 4073 files of `pak0.pk3` to `pak8.pk3` with
  the zlib built: 0 bad CRC;
- `ioq3ded` loads the native `qagame.so`, starts q3dm17 with bots and
  quits.

The client was played by hand on the Octane console, in a window and
fullscreen, with sound, and libcurl loaded for HTTPS. For 1.36_irix-5,
the codecs of the client were compared with brim_libvorbis and
brim_opusfile, and tried on 600 damaged files (see the release notes).

## Known issues

- On a VPro the colors are dithered (15-bit visual). `r_dither 0`
  turns dithering off, but smooth gradients then show bands.
- A pk3 downloaded from a server can carry its own `ui.qvm`. The engine
  then prefers it to the native `ui.so`, and the menu is slower
  (interpreted) and looks different. Moving the downloaded pk3 files
  out of the directory of the user (`~/.local/share/Quake3/baseq3`, or
  `~/.q3a/baseq3`) brings the menu of the game back. This is the
  behaviour of the original game, and it is kept.
- `r_smp 1` (drawing in a second thread) needs two processors, and was
  not tried on a dual Octane for this package.
- 1.36_irix-6 was not tried on an O2: its settings for the O2 are those
  of mzryz, who measured them on one.
- The audio driver sets the output rate of the machine to the game's
  rate (22050 Hz), and restores it at the end; the rate is shared by
  every program. `SDL_AUDIO_IRIX_KEEP_RATE=1` leaves it alone.

## Rebuilding

On IRIX 6.5.30 with MIPSpro 7.4.4m and the Brimwares (brim_sdl2,
brim_curl, gmake, tar, perl), from the root of this repository:

```
sh pkg/brim_ioquake3/build.sh                             # build, install into stage/brim_ioquake3
CHECK=1 PK3DIR=/path/to/baseq3 sh pkg/brim_ioquake3/build.sh   # the same, with the tests
sh tools/mkdist.sh brim_ioquake3                          # check the stage, make the tardist
```

`build.sh again` builds again in the tree of the last build, and
compiles only what a change of the patch needs: see the header of the
script (`RMOBJ`, when `Makefile.irix` changes).

## License

ioquake3 is (C) id Software and the ioquake3 contributors, GNU GPL
version 2 or later; the changes taken from the port of mzryz are under
the same license. The game data is not free and is not included.
