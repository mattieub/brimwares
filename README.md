# Brimwares

Brimwares are software packages for SGI IRIX 6.5.30, in the spirit of
Nekoware. They are made by [Brimbelle](https://brimbelle.org) and
distributed as inst tardists on
**[brimwares.brimbelle.org](https://brimwares.brimbelle.org/)**.

This repository holds what makes them: for each package, the build
script, the IRIX patches, the inst spec and map, and the release notes.
It also holds the tools that check and package the builds.

**Made with the help of AI.** The porting work is done together with
Claude, Anthropic's AI assistant. Claude works on the Octane through
an unprivileged shell account: it writes the build scripts and the
patches, runs the builds and the tests, and writes the release notes.
The decisions, the installation of the packages and the site are
Mattieu Baptiste's. Every commit says so with a `Co-Authored-By: Claude`
line.

## The approach

- **Everything is built natively on IRIX.** No cross-compilation is
  used. Each package is configured, compiled, tested and packaged on an
  SGI Octane (R12000 at 400 MHz) running IRIX 6.5.30.
- **MIPSpro first.** C is compiled by MIPSpro 7.4.4m (`c99`). gcc 4.7.4
  (`brim_gcc`, itself bootstrapped natively) is used only where MIPSpro
  cannot do the job: C++11, or projects built with Meson, which does not
  know MIPSpro. gcc 9.5.0 (`brim_gcc9`, bootstrapped by gcc 4.7) is
  kept for the packages that really need C++14, C++17 or C11: GCC 4.7
  is the last release that supports IRIX. Before the compiler of a C
  package is chosen, the constructions of GNU C, C11 and C23 that
  MIPSpro refuses are counted with the finders of `tools/mipspro/`:
  when they are in more than a few files, or one of them would need
  code to be restructured, the package needs C11 in that sense, and
  gcc 9 builds it. With gcc, C is always compiled as C99 or later.
- **The tests really pass.** The test suite of each package is run on
  IRIX. Its release notes give the numbers, and explain every failure or
  skipped test that remains. Libraries built by gcc are also checked by
  a small program built by MIPSpro against them (an ABI test).
- **Self-contained.** Packages install under `/usr/brimbelle`, as n32
  MIPS IV binaries tuned for the R12000; they run on any R5000 or later.
  No Nekoware, freeware or `/usr/local` package is needed to build or
  run them. Before a package is made, `tools/mkdist.sh` checks:
  - the run paths, and that no binary points into `/usr/local` or Nekoware;
  - the use of `errno` (thread-safe, `_SGI_MP_SOURCE`);
  - that no file falls outside the inst image (stray files).
- **IRIX fixes, not workarounds.** The patches fix the program for
  IRIX: a missing function is provided, a Linux-only path is guarded.
  When a test cannot run on IRIX (it would panic the kernel, it needs a
  service IRIX lacks), the release notes say which one and why. The
  pitfalls of MIPSpro and of the IRIX libc are documented once, in
  `tools/mipspro/` and `tools/libc/`, with test programs.

## Layout

```
pkg/brim_NAME/
    build.sh              build, install into stage/, check, test
    NAME-VERSION-irix.patch
    brim_NAME.spec        inst product description
    brim_NAME.map         file -> inst subsystem
    brim_NAME.txt         release notes (build, tests, known issues)
    brim_NAME.idb         the file list of the last package
    brim_NAME.instver     its inst version
    README.md             how the port was made (the larger packages)
tools/
    mkdist.sh             check a stage and make its tardist
    overlay.sh            build against packages not installed yet
    errnocheck.sh, strayscan.pl, mkidb.sh, atf-lite.sh
    mipspro/, libc/       MIPSpro and IRIX libc pitfalls, with test programs
pf-irix/                  the port of OpenBSD PF to IRIX, packaged by pkg/brim_pf:
    upstream/             the OpenBSD 8.0 sources, unchanged
    irix/                 the IRIX layer: kernel glue, IP hooks, pfctl build
    tests/, etc/          rule sets; README.md, the story of the port (in French)
```

The source archives (`dl/`), the build trees (`build/`), the stages
(`stage/`) and the tardists (`dist/`) are not in the repository. Each
build script names its archive; its release notes give the archive's
URL and SHA-256, checked at download against what upstream publishes.

## Building a package

On IRIX 6.5.30, with the Brimwares toolchain installed:

```
sh pkg/brim_NAME/build.sh        # build, install into stage/brim_NAME, test
sh tools/mkdist.sh brim_NAME     # check the stage, make dist/brim_NAME-VERSION.tardist
```

## Installing

Download the tardists from
[brimwares.brimbelle.org](https://brimwares.brimbelle.org/) and install
them as root with `inst -f` or `swmgr`. The prerequisites of each
package are declared in its spec, so inst asks for them.

## License

The build scripts, tools, specs, maps and release notes are under the
BSD 2-Clause license (see `LICENSE`). Each patch is under the license of
the software it modifies.
