# brim_perl: Perl 5.44.0 for IRIX 6.5

[Perl](https://www.perl.org/) 5.44.0, the latest stable release, built
with MIPSpro 7.4.4m for IRIX 6.5.30: the interpreter, the core modules
and the perl tools (`perldoc`, `cpan`, `prove`, `pod2man`, `xsubpp`,
`shasum`...). Integers are 64 bits.

IRIX keeps its own perl 5.004 in `/usr/bin/perl` for its scripts:
brim_perl does not replace it.

The release notes, [brim_perl.txt](brim_perl.txt), give every detail:
installation, Configure line, patches, tests and locales. This page
explains how the port was made, and why.

## Using it

Put `/usr/brimbelle/bin` before `/usr/bin` in `PATH`, or start scripts
with `#!/usr/brimbelle/bin/perl`. Modules installed later by `cpan` or
`perl Makefile.PL` go to `/usr/brimbelle/lib/perl5/site_perl`.

XS modules from CPAN are built with the compiler perl was built with:
`cc -n32`, MIPSpro (`perl -V:cc`). They build with the IRIX `make`. To
link a module statically into a new perl, use `gmake`.

## How it was made

1. **5.44.0-1, December 14.** perl's own IRIX hints
   (`hints/irix_6.sh`) are written for MIPSpro. They add `-c99`, as
   perl needs C99 since 5.36. Configure ran with them, and the build
   met a bug of MIPSpro and three problems of the IRIX headers and
   libc (see the patches).
2. **The test suite** ran on the Octane: 2675 scripts and 1288917
   tests in 3 h 18 min on the R12000 at 400 MHz (4 h 34 min for the
   whole build). Every failure is explained below.

## The choices

- **MIPSpro,** as the IRIX hints of perl expect. MIPSpro has a bug that
  inverts `!(bool)x` without a diagnostic: perl's macros are patched
  around it, and the build script checks `!5` and `!0` with the new
  perl.
- **64-bit integers** (`use64bitint`): the R12000 has 64-bit registers
  in n32 too. Floating point numbers are doubles.
- **No threads,** as most builds of perl. perl is still linked with
  libpthread: on IRIX, a module linked with a library that uses threads
  (such as the `libcrypto.so` of brim_libressl) can only be loaded by a
  program linked with libpthread.
- **For every MIPS IV system.** The architecture name is `irix-n32`
  (`irix-n32-64int`), not the `IP30-irix-64int` that perl would take
  from the machine.
- **A clean `Config.pm`.** No name of the build system. The library
  path is `/usr/brimbelle/lib32 /usr/lib32 /lib32`, without the
  `/usr/local` and o32 directories of the default, where MakeMaker
  would look for the libraries of a module.
- **Not built:** `GDBM_File` (no GDBM). `DB_File` uses the Berkeley DB
  1 of the IRIX libdb.

## The patches

| Patch | What it fixes |
|---|---|
| `perl-5.44.0-mipspro-cbool.patch` | MIPSpro compiles `!(bool)x` as `(bool)x`, at every optimization level (`tools/mipspro/notbool.c`). perl 5.44 defines `cBOOL(x)` as `((bool)(x))`, and many macros end in it: `!SvTRUE(sv)` and the like would be inverted. With MIPSpro, `cBOOL` gets back its old definition, `((x) ? (bool)1 : (bool)0)`. |
| `perl-5.44.0-irix-uintmax.patch` | The IRIX `UINTMAX_C()` is a cast, which C99 does not allow, and MIPSpro stops at the `#if` of `op_reg_common.h` that uses it. The same check is made with `unsigned long long` constants. |
| `perl-5.44.0-irix-unsetenv.patch` | IRIX 6.5 has no `unsetenv()`. `delete $ENV{X}` set `X` to the empty string for the programs started afterwards: `File::Glob` took an empty `HOME` for `~`. The entries of `X` are taken out of `environ` instead. |
| `perl-5.44.0-irix-setlocale.patch` | With `LANG=fr_FR`, a locale that IRIX lacks but whose language it has, perl died at start-up with a panic. The IRIX `setlocale()` gives each category the language alone (`fr`), but `LC_ALL` goes on giving the name asked. And IRIX takes a mixed `LC_ALL` only with a leading slash. `locale.c` gets a `setlocale()` layer for IRIX, as it has one for Windows. |

perl formats numbers with its own code, and gives no `%zu`, `%td` or
`%jd` to the IRIX printf, which does not know them.

## Tests

`gmake test`, one script at a time: 2675 scripts, 1288917 tests. 263
scripts are skipped, as not for this build or this system: threads,
dtrace, UTF-8 locales, network tests not asked for, porting checks that
need the git tree of perl.

4 scripts fail, because of the IRIX libc or the IRIX make:

| Script | Cause |
|---|---|
| `op/sprintf2` (1 test) | `sprintf("%.54g", 0.3)`: the IRIX printf gives at most 17 significant digits. |
| `ext/POSIX/t/fenv` (3 tests) | `FLT_ROUNDS` is a constant in the IRIX `<float.h>`. `fesetround()` and `fegetround()` work. |
| `ext/POSIX/t/time` (19 tests) | The IRIX `strftime()` knows neither `%z` nor `%s`. |
| `ExtUtils-MakeMaker/t/03-xsstatic` (6 of 36) | Linking an XS module statically needs a rule that the IRIX `make` does not understand. With `MAKE=gmake`, all 36 pass. |

With `LANG=fr_FR`, perl starts in French: `printf` with `use locale`
writes `3,50`, and `strftime` writes the French day and month names.

## Known issues

- IRIX has no UTF-8 locale. perl handles UTF-8 text all the same, but
  a `LANG` such as `en_US.UTF-8`, which many SSH clients send, gives
  the usual "Setting locale failed" warning and the C locale.
  `PERL_BADLANG=0` silences it.
- The C locale of IRIX is ISO 8859-1.

## Rebuilding

On IRIX 6.5.30 with MIPSpro 7.4.4m and brim_gmake, from the root of
this repository:

```
sh pkg/brim_perl/build.sh           # build, install into stage/brim_perl
CHECK=1 sh pkg/brim_perl/build.sh   # the same, with the test suite (about 3 hours more)
sh tools/mkdist.sh brim_perl        # check the stage, make the tardist
```

## License

Perl is under the GNU GPL version 1 or later, or the Artistic License.
The modules of the distribution are under the same terms, unless they
say otherwise.
