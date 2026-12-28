# brim_gcc: GCC 4.7.4 for IRIX 6.5

GCC 4.7.4 (C and C++) with GNU binutils 2.23.1, built natively on
IRIX 6.5.30 and installed in `/usr/brimbelle/gcc-4.7`.

GCC 4.7 is the last GCC release that supports IRIX. The target was
declared obsolete in 4.7 and removed in 4.8. This makes it the
reference GCC of the Brimwares: it is used where MIPSpro cannot do the
job (C++11, projects built with Meson), and it builds the newer
[brim_gcc9](../brim_gcc9/) when a package needs C++14/17 or C11.

The release notes, [brim_gcc.txt](brim_gcc.txt), give every detail:
installation, configure lines, patches, test results and known
issues. This page explains how the compiler was made, and why.

## How it was made

1. **A first compiler.** brim_gcc 4.7.4-1 and -2 were built in one
   stage by the gcc 4.7.1 of Nekoware. That was the only way to get a
   first GCC 4.7.4 on the machine.
2. **A clean bootstrap.** 4.7.4-3 is bootstrapped in three stages by
   4.7.4-2: stage 1 is built by the installed compiler, stage 2 by
   stage 1, stage 3 by stage 2. The objects of stages 2 and 3 must be
   identical. GCC checks this with `gmake compare`, and `build.sh`
   compares them again: 2017 objects, all identical, apart from the
   checksum objects of cc1 and cc1plus, which GCC itself leaves out.
   GMP, MPFR and
   MPC are built in the GCC tree at each stage, and compared too.
   Nothing of Nekoware is used at build time: `build.sh` checks that
   no `config.log` saw it.
3. **binutils by the new compiler.** GNU as and the binary tools are
   then built by the new GCC. Their test suites run on IRIX, and so do
   those of GMP, MPFR and MPC.
4. **The GCC test suites.** The gcc, g++, libstdc++ and libgomp test
   suites ran on IRIX (DejaGnu, expect and Tcl of the Brimwares):
   18 h 42 min on the R12000 at 400 MHz. Every failure is explained in
   the release notes.

## The choices

- **GNU as, the IRIX linker.** GCC emits assembly for GNU as, so the
  package includes it, in the `brim_gcc.sw.binutils` subsystem. The
  link is done by the IRIX `ld` (ld32 and ld64): GNU ld cannot link
  for IRIX, and is not built. GNU strip damages IRIX objects and is
  not built either; use `/usr/bin/strip`.
- **Static runtime libraries.** libgcc, libstdc++ and libgomp are
  static (`--disable-shared`). A program built by this GCC needs only
  the IRIX libraries at run time, and no package depends on the
  compiler once built. The cost: do not throw C++ exceptions or pass
  standard library objects across shared libraries that each contain
  their own libstdc++.
- **n32 and 64.** Both multilibs are built. n32 MIPS IV is the
  default (`--with-arch=mips4 --with-abi=n32`); `-mabi=64` builds
  64-bit programs. o32 is not supported.
- **Tuned for the R12000.** `--with-tune=r12000` schedules for the
  R10000/R12000 unless `-mtune` is given. The code still runs on any
  MIPS IV system, R5000 included.
- **`-pthread` means `_SGI_MP_SOURCE`.** In a program linked with
  libpthread, IRIX keeps a global `errno` and one for each thread.
  Only the files that see `_SGI_MP_SOURCE` use the one of the thread.
  `-pthread` defines it, so that every file of a threaded program
  agrees (a bug seen in git otherwise).
- **No `/usr/brimbelle/include` by default.** `--with-local-prefix`
  points to the compiler's own prefix: the `zlib.h` or `iconv.h` of the
  Brimwares must not hide those of IRIX in a program that links with
  the IRIX libraries. A program gives its own `-I`, `-L` and
  `-rpath`, as with MIPSpro.
- **Not built:** LTO, graphite, NLS, libssp (`-fstack-protector`).
  Languages other than C and C++.

## The patches

| Patch | What it fixes |
|---|---|
| `gcc-4.7.4-libgomp-irix.patch` | libgomp asked for `_SC_NPROCESSORS_ONLN`, which IRIX names `_SC_NPROC_ONLN`: OpenMP programs ran one thread on multiprocessor systems. |
| `gcc-4.7.4-wctype-irix.patch` | `std::ctype<wchar_t>::is()` tested one class bit at a time, but an IRIX class is several bits: wide streams did not skip white space. |
| `gcc-4.7.4-pthread-irix.patch` | `-pthread` also defines `_SGI_MP_SOURCE` (see above). |
| `gcc-4.7.4-mpfr-src.patch` | The configure of GCC 4.7 does not know the `src/` directory of MPFR 3.1. |
| `gcc-4.7.4-gmp-inttypes.patch` | GMP 5.1.3 does not include `<stdint.h>` when `<inttypes.h>` exists, and the IRIX `<inttypes.h>` lacks the `int_least` types outside MIPSpro's c99 mode. |
| `binutils-2.23.1-readelf-irix.patch` | `readelf -p` printed with `%6tx`, which the IRIX printf does not know: an endless stream of spaces. |

## Test results

GCC test suites, n32, December 15 and 16 2026:

| Suite | Pass | Fail | Expected fail | Unsupported |
|---|---:|---:|---:|---:|
| gcc | 63613 | 20 | 112 | 1094 |
| g++ | 46132 | 7 | 287 | 845 |
| libstdc++ | 7767 | 8 | 44 | 631 |
| libgomp | 1251 | 0 | 0 | 3 |

The release notes explain each failure. Most come from the platform:
IRIX starts programs with denormals flushed to zero, the IRIX
`long double` is a double-double, and the MIPS16 tests target code
that IRIX does not run. A few are real bugs, described there too: a
lambda returning `nullptr`, converted to a pointer to member function,
gives a non-null value, and a `ctype<char>` built with a table returns
the classic table.

## Rebuilding

On IRIX 6.5.30 with the Brimwares installed (brim_gcc 4.7.4-2 or
later, bash, gmake, gtar, bzip2; dejagnu for the tests), from the root
of this repository:

```
sh pkg/brim_gcc/build.sh             # bootstrap, install into stage/brim_gcc
sh pkg/brim_gcc/build.sh testsuite   # GCC, libstdc++ and libgomp test suites (about a day)
sh tools/mkdist.sh brim_gcc          # check the stage, make the tardist
```

The steps can also be run one by one: `gcc`, `compare`, `install`,
`depcheck`, `binutils`, `finish`. With `CHECK=1`, the GMP, MPFR, MPC
and binutils test suites run too.

## Using it

```
PATH=/usr/brimbelle/gcc-4.7/bin:$PATH
gcc -std=gnu99 -O2 -o prog prog.c
g++ -std=c++11 -O2 -pthread -o prog prog.cc
```

C defaults to `gnu89`: give `-std=gnu99` or later. In gnu89 mode, the
IRIX `<math.h>` hides C99 functions such as `round`. C++ defaults to
`gnu++98`, and the C++11 support of GCC 4.7 is partial. The release
notes list the IRIX pitfalls that a program built by GCC can meet,
such as the IRIX printf, which knows neither `%zu` nor `%td`.
