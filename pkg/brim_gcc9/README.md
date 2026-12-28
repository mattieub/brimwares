# brim_gcc9: GCC 9.5.0 for IRIX 6.5

GCC 9.5.0 (C and C++), built natively on IRIX 6.5.30 and installed in
`/usr/brimbelle/gcc-9`, beside GCC 4.7.4 ([brim_gcc](../brim_gcc/)).
It brings C11/C17 and C++14/C++17 (C++17 is complete in GCC 9).

GCC 4.7 is the last GCC release that supports IRIX; this GCC 9 is not
an upstream port. So the Brimwares use it only when a package really
needs it: newer software that requires C++14/17 or C11. Everything
else stays with MIPSpro, or with GCC 4.7 when MIPSpro cannot do the
job. A package moves to GCC 9 when it is updated to a version that
needs it, not before.

The release notes, [brim_gcc9.txt](brim_gcc9.txt), give every detail:
installation, configure line, patches, test results and known issues.
This page explains how the compiler was made, and why.

## Where the IRIX port comes from

GCC removed the IRIX target in 4.8. The
[SGUG RSE](https://github.com/sgidevnet/sgug-rse) project brought it
back for GCC 9.2.0, and its patch (`gcc.sgifixes.patch`) is the base
of this one. The differences:

- **The IRIX linker.** SGUG links with GNU ld. The Brimwares link with
  the IRIX ld (ld32, ld64), as GCC 4.7 does: the patch is built without
  `IRIX_USING_GNU_LD`, and the two SGUG patches about the `-z relro`
  option of GNU ld are not needed.
- **A native bootstrap.** The compiler is bootstrapped in three stages
  on IRIX, from brim_gcc 4.7.4-3, and stages 2 and 3 are compared (see
  below).
- **The fixes of brim_gcc 4.7.** The IRIX fixes made for GCC 4.7 are
  carried over: the CPU count of libgomp, the wide character classes
  of libstdc++, `-pthread` and `_SGI_MP_SOURCE`, GMP in the tree.

## How it was made

1. **The source.** The gcc-9.5.0 archive is checked against the
   checksums published by GNU.
2. **Rebasing the SGUG patch.** 91 of its 94 hunks apply to 9.5.0 as
   they are. The other 3 are counters in the generated
   `fixincludes/fixincl.x`, recounted by hand.
3. **The bootstrap.** Stage 1 is built by brim_gcc 4.7.4-3, stage 2 by
   stage 1 and stage 3 by stage 2, with GMP, MPFR and MPC in the tree.
   It stopped twice, and `build.sh resume` took it up again in the
   same tree each time:
   - **Out of memory.** `genautomata`, which builds the pipeline models
     of the MIPS processors while GCC is built, needs about 2.4 GB:
     more than an n32 process can have. The patch of GCC PR 77510
     (Chenghua Xu, 2020) brings it down to about 640 MB.
   - **libgomp in 64-bit.** In 64-bit, the IRIX `<inttypes.h>` defines
     `PRIu64` as `"llu"` while `uint64_t` is `unsigned long`. libgomp,
     built with `-Werror`, stopped on it, so the patch gives it the
     right formats.

   The bootstrap ran from December 24 at 19:53 to December 26 at
   05:02, with both stops. The objects of stages 2 and 3 are identical:
   2338 objects compared by `gmake compare`, then again by `build.sh`.
4. **Smoke tests.** In n32 and in 64-bit: C11, C++17 (structured
   bindings, `if constexpr`, `std::optional`, `std::variant`,
   `std::filesystem`, `std::to_chars`, threads, `std::async`,
   exceptions, wide streams) and OpenMP programs build and give the
   right results.
5. **The test suites.** The gcc, g++, libstdc++ and libgomp test
   suites ran on IRIX, then the libgomp suite again in 64-bit. Every
   failure was classified, and the doubtful ones were run again by
   hand.
6. **The libstdc++ fixes.** The libstdc++ suite found four IRIX
   problems in the library itself (see the patches). They are fixed,
   and the tests that found them were run again.

## The choices

The same as brim_gcc 4.7, for the same reasons:

- **GNU as, the IRIX linker.** GCC 9 uses the GNU as 2.23.1 of brim_gcc
  (`brim_gcc.sw.binutils` is a prerequisite) and `/usr/bin/ld`. Only
  the binutils subsystem of brim_gcc is needed, not its compilers.
- **Static runtime libraries.** libgcc, libstdc++ and libgomp are
  static. A program built by GCC 9 needs only the IRIX libraries at run
  time: a package built with it does not depend on brim_gcc9 once
  built.
- **n32 by default, 64 too,** MIPS IV, tuned for the R12000.
- **`-pthread` defines `_SGI_MP_SOURCE`,** so every file of a threaded
  program uses the `errno` of the thread.

GCC 9 also needs these:

- `--disable-tls`: IRIX has no thread-local storage. `__thread` and
  `thread_local` are emulated by libgcc on pthread keys: slower, but
  right.
- `--disable-lto --disable-plugin`: LTO needs a linker plugin, which
  the IRIX ld does not have, and plugins need shared libraries.
- libsanitizer, libitm and libvtv are not ported to IRIX.

## The patches

| Patch | What it does |
|---|---|
| `gcc-9.5.0-irix.patch` | The IRIX target of SGUG RSE, rebased onto 9.5.0, linking with the IRIX ld; `-pthread` defines `_SGI_MP_SOURCE`. |
| `gcc-9.5.0-libgomp-irix.patch` | libgomp counts the CPUs with `_SC_NPROC_ONLN`, the IRIX name; the right `PRIu64` formats in 64-bit. |
| `gcc-9.5.0-wctype-irix.patch` | `std::ctype<wchar_t>::is()` tests the whole mask of an IRIX class, which is several bits. |
| `gcc-9.5.0-gmp-inttypes.patch` | GMP 5.1.3 in the tree includes `<stdint.h>` too. |
| `gcc-9.5.0-mips-automaton.patch` | GCC PR 77510: `genautomata` fits in memory. Only the scheduling models of some recent MIPS cores change (`-mtune`); the R10000/R12000 model is untouched. |
| `gcc-9.5.0-libstdc++-irix.patch` | Four IRIX fixes in libstdc++: `operator new` throws `std::bad_alloc` above `PTRDIFF_MAX`, as the IRIX `malloc` returns a small block, or crashes, for sizes close to `SIZE_MAX`; aligned `new` asks `memalign` for at least the alignment of a `long`, as smaller ones fail; the numbers written by streams use the C99 `vsnprintf` of IRIX (`_xpg5_vsnprintf`), as the default one returns a wrong length when the output is truncated, which cut long fixed-point numbers; `in_avail()` on a file finds its size, as `FIONREAD` gives 0 there. |

## Test results

The suites ran from December 26 at 05:25 to December 28 at 08:39,
about 51 hours, in n32; then the libgomp suite in 64-bit, on
December 28 from 08:40 to 10:15.
The figures are those of the run, before the libstdc++ fixes.

| Suite | Pass | Fail | Expected fail | Unresolved | Unsupported |
|---|---:|---:|---:|---:|---:|
| gcc | 102080 | 432 | 428 | 5 | 2211 |
| g++ | 121458 | 22 | 511 | 0 | 6609 |
| libstdc++ | 11692 | 43 | 80 | 3 | 969 |
| libgomp | 2334 | 5 | 2 | 1 | 258 |
| libgomp, 64-bit | 2334 | 5 | 2 | 1 | 258 |

No test made the compiler fail (no internal compiler error).

- **gcc:** the 432 failures are in 90 tests. 327 are in 53 tests of
  `gcc.target/mips` written for MIPS Linux: the o32 ABI, little-endian,
  MIPS16 and microMIPS, MIPS-3D, paired-single, Loongson and Octeon,
  the 2008 NaN, interrupt handlers, or code that needs binutils newer
  than GNU as 2.23. Most of the others come from the platform: IRIX
  flushes denormals to zero (9 tests pass once that is turned off),
  the IRIX printf and libm, the double-double `long double`, code
  that is always PIC. Four are defects of GCC 9 on IRIX: see the known
  issues below.
- **g++:** the 22 failures are in 7 tests: 3 also fail in C, one
  expects a message of GNU ld, one needs `__cxa_thread_atexit` of
  glibc (it fails on Solaris too), one met the `malloc` of IRIX (it
  passes with the libstdc++ patch).
- **libstdc++:** 19 failures are fixed by the libstdc++ patch: the
  tests of the areas it changes ran again in n32 and in 64-bit, 265
  pass and only the 2 failures of `malloc` alignment remain. The other
  24 come from the platform: the IRIX `iconv`
  has no `ascii`, the IRIX libc has no `_Exit`, the double-double
  `long double`, the classification macros of the IRIX `<math.h>`,
  the `wcstod` and the 8-byte alignment of `malloc` (see below);
  3 `std::future` tests are linked without `-pthread`, and the
  pthread stubs of the IRIX libc then fail; 3 also fail with GCC 4.7.
- **libgomp:** one test names a variable `end`, a symbol that the
  IRIX ld reserves (4 failures); the IRIX `<complex.h>` does not work
  in C++ (1 failure, 1 unresolved). The 64-bit run fails the same
  tests, and only those.

For comparison, the results of Raion's GCC 9.4.0 for IRIX, posted in
the thread below, had 718, 44, 142 and 86 failures in the same four
suites.

## Others' work

The [GCC on IRIX](https://forums.irixnet.org/thread-2950.html) thread
of the IRIX Network forums records the problems met by others while
building newer GCC releases on IRIX. This build was checked against
them:

| Problem reported | Here |
|---|---|
| Cross-compiled builds, without bootstrap | Native 3-stage bootstrap, stages 2 and 3 identical |
| Assembler errors for MIPS IV instructions in a MIPS III build | MIPS IV from end to end |
| libstdc++ does not build (`__restrict`, mutex initializers, `wcsftime`, `wcstof`) | Builds without hand-edited IRIX headers (fixincludes makes the fixes); checked by tests in n32 and 64-bit |
| libgomp sees one CPU | Fixed (`_SC_NPROC_ONLN`) |
| The IRIX tar truncates long file names | The archive is unpacked with GNU tar |
| The 64-bit multilib is broken, libgomp first | Built; the libgomp test suite gives the same results in 64-bit as in n32 |
| LTO does not work | Not built (no linker plugin) |
| Only C and C++ work | Only C and C++ are built |

## Rebuilding

On IRIX 6.5.30 with brim_gcc 4.7.4-3 and the build tools of the
Brimwares (bash, gmake, gtar, xz; dejagnu for the tests), from the
root of this repository:

```
sh pkg/brim_gcc9/build.sh             # bootstrap, install into stage/brim_gcc9
sh pkg/brim_gcc9/build.sh testsuite   # gcc, g++, libstdc++ and libgomp test suites (more than a day)
sh tools/mkdist.sh brim_gcc9          # check the stage, make the tardist
```

The steps can also be run one by one: `gcc`, `compare`, `install`,
`finish`; `resume` takes the bootstrap up again where it stopped.

## Using it

```
PATH=/usr/brimbelle/gcc-9/bin:$PATH
gcc -O2 -o prog prog.c                     # C17 (gnu17) by default
g++ -std=c++17 -O2 -pthread -o prog prog.cc  # gnu++14 by default
```

## Known issues

Four defects of GCC 9 on IRIX, found by the test suites. None is on
by default, and no package of the Brimwares meets them, so they are
not fixed:

- `__builtin_setjmp` and `__builtin_longjmp`, the GCC builtins, break
  the stack at `-Os`. The `setjmp` and `longjmp` of the libc work, and
  so do the builtins at `-O2`.
- `-freorder-blocks-and-partition` (off by default) makes code that
  the IRIX ld refuses (`FATAL 23: Relocation entry has bad type`).
- An unprototyped (K&R) function gets a wrong value for a `_Float32`
  parameter.
- Converting an `__int128` to a floating type ignores the rounding
  mode `FE_UPWARD`.

Some IRIX pitfalls remain whatever the compiler:

- The IRIX printf knows neither `%zu`, `%td` nor `%hhd`.
- With a strict standard, as `-std=c99`, `<stdio.h>` gives the old
  `snprintf` and `vsnprintf`, which return a wrong length when the
  output is truncated. The GNU modes (`gnu99`, `gnu17`, the default)
  give the C99 ones.
- IRIX starts programs with denormals flushed to zero.
- In 64-bit, `-Wformat` warns about `PRIu64` and `PRIx64` (see above).
- `malloc` misbehaves for sizes close to `SIZE_MAX` (see the patches).
- `malloc`, and so `operator new`, align blocks to 8 bytes, while
  `max_align_t` and `long double` want 16. No MIPS IV instruction
  needs more than 8: only code that checks the alignment notices.
- `wcstod` and `wcstold` corrupt the heap for numbers longer than about
  100 characters; `std::stod` on a wide string meets it. `strtod` is
  right.
- The IRIX libc has no `_Exit`.

The release notes describe them, with the workarounds.
