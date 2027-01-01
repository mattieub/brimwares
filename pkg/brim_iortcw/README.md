# brim_iortcw: Return to Castle Wolfenstein for IRIX 6.5

[iortcw](https://github.com/iortcw/iortcw), the maintained engine of
Return to Castle Wolfenstein, built with MIPSpro 7.4.4m for IRIX
6.5.30. This package is the single player game: the client `iowolfsp`
and its native game modules. The source is iortcw git 438e7d4 (May 26
2024), shown as 1.51d_irix. The multiplayer half of iortcw is not
built.

The game data is not included. You need the single player files of the
game, patched to 1.41: `pak0.pk3` and `sp_pak1.pk3` to `sp_pak4.pk3`.

The release notes, [brim_iortcw.txt](brim_iortcw.txt), give every
detail: installation, patches, tests and dependencies. This page
explains how the port was made, and why.

## Playing it

Put the pk3 files in `/usr/brimbelle/share/iortcw/main` (as root, for
every user) or in `~/.wolf/main`, then run `iowolfsp`, or open it from
the Games page of the Icon Catalog. Leave `fs_basepath` alone: the
native modules are looked for there.

## How it was made

iortcw is the engine of Quake III, extended for Wolfenstein. The port
follows [brim_ioquake3](../brim_ioquake3/), and brings over its IRIX
changes: the build with MIPSpro and a hand-written makefile, the VPro
visual and the scaled fullscreen, the sky in front of the far plane,
the aligned render commands, the faster start, the errno of the
thread. Then came the problems of its own:

1. **The renderer did not start.** It required `glMultiTexCoord4f`, an
   OpenGL 1.3 function that only the OpenGL ES build uses. The VPro has
   OpenGL 1.2.
2. **SIGBUS when a map was loaded.** The bot library packed the
   key/value pairs of the map entities, which hold pointers, after
   strings of any length. They are aligned now.
3. **The splines are C++.** They are built by MIPSpro `CC`, and the
   client is linked by it.

The start was then made faster, as in ioquake3: the dedicated server
starts in 1.6 s instead of 4.5 s, and loads the first map, escape1, in
4.3 s instead of 9.0 s.

1.51d_irix-2 brings two speed-ups of brim_ioquake3 1.36_irix-6: each
picture is copied to the screen without waiting for the monitor
(`r_copyFrame 1`, the default; a little tearing may show), and the
sound is mixed ahead only as far as the last frames need. On the
Octane (R12000 400 MHz, VPro V6), a timedemo of a demo recorded in
escape1 gives:

| Display | 1.51d_irix-1 | 1.51d_irix-2 |
|---|---|---|
| 640x480 window | 38.4 fps | 44.4 fps |
| 640x480 fullscreen, scaled to the screen | 28.7 fps | 40.2 fps |
| 800x600 fullscreen, scaled | 23.9 fps | 30.3 fps |
| 1280x1024 fullscreen (swapped) | 18.2 fps | 18.3 fps |

The sound costs less than 1 % in this demo: the new mix-ahead changes
nothing measurable there.

## The choices

- **MIPSpro, not gcc**, as for every C program of the Brimwares.
- **Single player first.** The multiplayer game is a separate engine in
  the source tree; it may come later.
- **Native game modules only.** The single player game has no QVM
  bytecode: `qagame`, `cgame` and `ui` are always the modules of the
  package. They export only `vmMain` and `dllEntry`, as in ioquake3.
- **The libraries of the Brimwares.** zlib, libjpeg and SDL2 come from
  brim_zlib, brim_libjpeg and brim_sdl2. No OpenAL, Ogg Vorbis, Opus,
  VoIP, Mumble, HTTP downloads nor FreeType: the game data has WAV
  sounds and its fonts as images.
- **The OpenGL 1 renderer only.** The OpenGL 2 renderer needs GLSL
  shaders, which the VPro does not have.

## The patches

All are in `iortcw-438e7d4-irix.patch`:

| Where | What it does |
|---|---|
| `SP/Makefile.irix` (new) | The build with MIPSpro `c99 -O2` and `CC`: client, native modules, a dedicated server for the tests, and `pk3check`. The IRIX section of the upstream Makefile hands gcc options to `c99`. |
| `renderer/qgl.h` | `glMultiTexCoord4f` required only in the OpenGL ES build. |
| `botlib/be_aas_bspq3.c` | The entity key/value pairs aligned. |
| `renderer`: `tr_cmds.c`, `tr_local.h`, `tr_backend.c` | Render commands aligned for their `double` members, as in ioquake3. |
| `renderer/tr_sky.c` | The sky and sun drawn just in front of the far plane, as in ioquake3. |
| `sdl/sdl_glimp.c` | The 15-bit visual, the scaled fullscreen, the usual screen sizes, `r_dither`, as in ioquake3; `r_copyFrame`, on by default, from the IRIX port of ioquake3 by [mzryz](https://github.com/mzryz/ioq3), as in brim_ioquake3 1.36_irix-6. |
| `client/snd_dma.c` | The sound mixed ahead only as far as the last frames need (`s_mixAheadMin`), as in brim_ioquake3 1.36_irix-6. |
| `qcommon/msg.c`, `zlib-1.2.11/ioapi.c` | The faster start, as in ioquake3. |
| `sys/sys_unix.c` | `putenv` for `setenv` and `unsetenv`. |
| `splines/util_str.h` | `__attribute__` hidden from MIPSpro `CC`. |
| `SP/misc/irix/pk3check.c` (new) | Reads every entry of the pk3 files through the `unzip.c` and `ioapi.c` of the game and checks the CRCs. |

Before the build, every C file was checked against the known
miscompilations of MIPSpro 7.4.4m, with the finders of `tools/mipspro/`:
none was found.

## Tests

`CHECK=1 build.sh` runs two tests on the game data:

- `pk3check` reads the 7993 entries of the pk3 files: 0 bad CRC;
- the dedicated server loads the native `qagame.sp.mips.so`, starts
  escape1 with the bots' area files, and quits.

By hand, on the Octane console, with sound: the menus, and escape1
played for a while; the packaged client loads escape1 and starts the
game with its HUD (the game code takes 15 s to start). 1.51d_irix-2:
the timedemo in each display mode, and escape1 in a window with screen
grabs.

## Known issues

- On a VPro the colors are dithered (15-bit visual), and with 16 bits
  of color or fewer the engine turns overbright lighting off: the
  picture is darker than with a 24-bit visual.
- The VPro has one texture unit and no multitexture extension: the
  lightmaps take a second pass.
- The audio driver sets the output rate of the machine to the game's
  rate, and restores it at the end. `SDL_AUDIO_IRIX_KEEP_RATE=1`
  leaves it alone.

## Rebuilding

On IRIX 6.5.30 with MIPSpro 7.4.4m (`c99` and `CC`) and the Brimwares
(brim_sdl2, brim_zlib, brim_libjpeg, gmake, tar, perl), from the root
of this repository:

```
sh pkg/brim_iortcw/build.sh                            # build, install into stage/brim_iortcw
CHECK=1 PK3DIR=/path/to/main sh pkg/brim_iortcw/build.sh   # the same, with the tests
sh tools/mkdist.sh brim_iortcw                         # check the stage, make the tardist
```

`build.sh again` builds again in the tree of the last build, and
compiles only what a change of the patch needs: see the header of the
script (`RMOBJ`, when `Makefile.irix` changes).

## License

The Return to Castle Wolfenstein single player source code is (C) id
Software, with the changes of the iortcw contributors, GNU GPL version
3 with additional terms. The copy of `r_copyFrame` comes from the port
of mzryz, under the GNU GPL version 2 or later. The game data is not
free and is not included.
