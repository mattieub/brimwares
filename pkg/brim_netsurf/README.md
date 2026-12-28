# brim_netsurf: NetSurf 3.11 for IRIX 6.5

[NetSurf](https://www.netsurf-browser.org/) 3.11, a small web browser
with its own engine, for IRIX 6.5.30. It reads HTML and CSS, shows PNG,
JPEG, GIF, BMP and SVG images, and speaks HTTPS through libcurl and
LibreSSL. JavaScript (Duktape) is built in, but off, as upstream ships
it. It comes with two frontends:

- `netsurf-fb`, the framebuffer frontend, drawn in an SDL window under
  X, light on resources;
- `netsurf-gtk3`, the GTK 3 frontend: menus, tabs, a toolbar, the
  preferences, bookmarks, history and cookies windows, and the GTK file
  chooser.

The release notes, [brim_netsurf.txt](brim_netsurf.txt), give every
detail: installation, patches, tests and dependencies. This page
explains how the port was made.

## Where the port comes from

This package is built on Mattieu's own IRIX port of NetSurf, made with
gcc 4.7 for `/usr/local` before the Brimwares. That port did the big
work:

- the IRIX C library: C99 `snprintf` and `vsnprintf`, the functions
  that IRIX lacks (`strndup`, `getline`, `getopt_long`...), a monotonic
  clock;
- big-endian colours, for the SDL visual of IRIX;
- the framebuffer frontend made usable: text selection and the
  clipboard, the AZERTY keyboard, window resizes under 4Dwm, and
  downloads, which upstream does not have;
- a path rasteriser for the framebuffer (Bezier curves, filling rules,
  opacity, anti-aliasing): upstream draws no path there, so no SVG was
  shown.

The Brimwares rebuilt it for `/usr/brimbelle`, against their own
libraries, with nothing of Nekoware, and added to it:

1. **3.11-1, December 18.** The port built against curl and LibreSSL 4,
   GNU libiconv, and SDL 1.2 from
   [sdl12-compat](../brim_sdl12compat/) on SDL2 (the port was made
   with the SDL 1.2.15 of Nekoware). The window title in Latin-1, the
   encoding of the locale; the euro sign from the keyboard.
2. **3.11-2, December 19.** The screen saver works while NetSurf is
   open: SDL2, under sdl12-compat, kept it off, as for a game.
3. **3.11-3, December 24.** The GTK 3 frontend, once
   [brim_gtk3](../brim_gtk3/) existed.
4. **3.11-4, December 26.** The GTK windows built from NetSurf's `.ui`
   files are translated (see the patches).

## The choices

- **GCC 4.7, not MIPSpro.** The port was made with gcc 4.7 and is
  built with it. C is compiled as C99, with
  `-Werror=implicit-function-declaration`.
- **Static NetSurf libraries.** libcss, libdom, libhubbub, libsvgtiny
  and the other NetSurf libraries are built into a private prefix and
  linked into both frontends. Nothing of them is installed.
- **libiconv of the Brimwares.** The IRIX iconv knows neither
  ISO-8859-1 nor WINDOWS-1252; the build checks that libparserutils
  uses GNU libiconv.
- **SVG through libsvgtiny** in both frontends, not librsvg.
- **JavaScript off by default,** as upstream: NetSurf finds it
  experimental. `--enable_javascript=1` turns it on.
- **Not built:** libnslog (no `-v` log).

## The patches

All are in `netsurf-all-3.11-irix.patch`:

| Area | What it does |
|---|---|
| Build | `Makefile.config` (Duktape, SVG, OpenSSL on); no `_POSIX_C_SOURCE` nor `_XOPEN_SOURCE`, which hide the SGI interfaces; the ld32 names of `--whole-archive`; `-lX11` after `-lnsfb`, as ld32 reads libraries in order. |
| The IRIX C library | `irix/c99_snprintf.h`: the IRIX `snprintf(NULL, 0, ...)` returns -1, which broke the User-Agent (HTTP 400). No `%zu`, on which the IRIX printf loops forever. The missing `strndup`, `strcasestr`, `getline` and `getopt_long`. `CLOCK_SGI_CYCLE` for the monotonic clock. `LC_NUMERIC` kept at "C", or the decimals of SVG were cut with `LANG=fr`. The OpenSSL 1.1 API for LibreSSL 4. |
| Big-endian | Toolbar icons and bitmaps in the byte order that libnsfb and the SDL surface expect; the surface format read again after a resize. |
| Framebuffer frontend | Text widget (selection, clipboard, UTF-8 input, dead keys, the euro sign); window resizes under 4Dwm; downloads (`download.c`, new); the path rasteriser (`fbpath.c`, new); the window title in Latin-1; the screen saver allowed. |
| SVG | libsvgtiny reads `fill-rule`, `fill-opacity`, `stroke-opacity` and `opacity`; each reformat no longer doubles the shapes drawn. |
| GTK frontend | `realpath` into a buffer (IRIX has no `realpath(path, NULL)`); `getline` for "View source"; `XDG_DATA_DIRS` of the Brimwares; the window icon as PNG, as gdk-pixbuf has no XPM loader; `gettext.c` (new), see below. |

The translated GTK windows: GtkBuilder translates the windows through
`gettext`, and NetSurf defines `gettext` to give its own messages. The
GLib and GTK of the Brimwares are built with GNU libintl, whose
`<libintl.h>` renames the functions `libintl_gettext`...: the
Preferences, Downloads, History, Bookmarks and Cookies windows showed
their message keys (`preferencesTitle`). `gettext.c` defines the
`libintl_` names too: a string with no domain goes to the messages of
NetSurf, one of a named domain (`gtk30`, `glib20`) to libintl, so that
GTK keeps its own translations.

## Tests

NetSurf has no test suite for the browser. The build script builds the
`monkey` frontend, which has no display and is driven on its standard
input, and loads pages of a small HTTP server on 127.0.0.1 with it:

- the title of the page is read;
- the User-Agent sent is `Mozilla/5.0 (IRIX64) NetSurf/3.11` (the C99
  `snprintf` at work);
- a page whose title comes from a script has no title by default, and
  gets it with `--enable_javascript=1`.

By hand, `monkey` loads https://www.netsurf-browser.org/ with the
status "secure" (the certificates of brim_libressl). On an Octane
(R12000 400 MHz, VPro):

- a test page with text, colours, PNG, JPEG, GIF and SVG images
  (a frame with an evenodd hole, a disc at 50% opacity, a curve), and
  a form, in both frontends: all drawn right;
- typing on a German keyboard, with dead keys and the euro sign;
- the screen saver starting with NetSurf open (checked by Mattieu).

## Known issues

- SVG radial gradients, `stop-opacity` and `spreadMethod` are not
  drawn (libsvgtiny). The opacity of a group is applied to each shape.
- JavaScript is ECMAScript 5.1 with a part of the DOM.
- `netsurf-fb` takes only short options (`-f`, `-w`, `-h`, `-b`): IRIX
  has no `getopt_long`. NetSurf's own options are given as
  `--NAME=VALUE`.
- Under 4Dwm, a page title with a character outside Latin-1 (a dash, a
  typographic quote, the euro sign) does not reach the title of the
  GTK window (a limit of GDK, see brim_gtk3).

## Rebuilding

On IRIX 6.5.30 with brim_gcc and the Brimwares (bash, gmake, perl,
bison, flex, m4, gperf, tar; the libraries listed in the release
notes), from the root of this repository:

```
sh pkg/brim_netsurf/build.sh         # build (1 h 40), install into stage/brim_netsurf, test
sh pkg/brim_netsurf/build.sh again   # after a change of the patch: build only what it changes
sh tools/mkdist.sh brim_netsurf      # check the stage, make the tardist
```

## License

NetSurf is (C) the NetSurf developers, GNU GPL version 2; its libraries
are under the MIT license; Duktape is (C) the Duktape authors, MIT
license.
