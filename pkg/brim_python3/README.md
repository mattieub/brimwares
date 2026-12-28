# brim_python3: Python 3.15.3 for IRIX 6.5

[Python](https://www.python.org/) 3.15.3 for IRIX 6.5.30: the CPython
interpreter, its standard library, and pip 26.3. The extension modules
use the libraries of the Brimwares: `ssl` (LibreSSL), `sqlite3`,
`ctypes` (libffi), `readline`, `curses`, `lzma`, `bz2`, `zlib`,
`pyexpat`, and `tkinter` with IDLE. It is the Python that runs
Meson ([brim_meson](../brim_meson/)) for the builds of the Brimwares.

The package has four parts: `sw.base` (the interpreter, the library and
pip), `sw.tk` (tkinter, IDLE, turtle), `sw.hdr` (to build C
extensions), and `sw.test`, the test suite (180 MB, not installed by
default).

The release notes, [brim_python3.txt](brim_python3.txt), give every
detail: installation, configure line, each change of the patch, and
each test failure. This page explains how the port was made, and why.

## Using it

```
python3
pip3 install --user requests       # into ~/.local
python3 -m venv ~/venv             # or into a virtual environment
```

`/usr/brimbelle` belongs to root: install packages from PyPI with
`--user` or in a virtual environment. pip builds C extensions with
brim_gcc and the flags of this build (`gcc -std=gnu11`). This was
checked with a module built from source by pip and setuptools.

## How it was made

1. **3.15.3-1, December 22.** CPython built with gcc 4.7, then the IRIX
   libc and kernel, one surprise at a time (see the patch). The full
   test suite ran on the Octane: 10 h 10 min on the R12000 at 400 MHz.
   Each test file that failed was looked at again in verbose mode.
   Three faults found that way were fixed and their tests run again:
   the shared memory of `multiprocessing`, `cmath.phase()`, and some
   functions of `math`.
2. **3.15.3-2, December 22.** The `.pyc` files are in checked-hash mode.
   In -1 they held the time of the build, and `inst` gives installed
   files the time of the installation. Python found every `.pyc` stale
   and compiled the standard library again at each start, without
   being able to save it: `meson --version` took 34 s instead of 8 s.
   Python was not built again: only the `.pyc` were compiled again,
   by `repyc.py`.

## The choices

- **GCC 4.7, not MIPSpro.** CPython needs C11 and the `__atomic`
  builtins of gcc. gcc 4.7 has them, though CPython asks for 4.8, and
  has no `<stdatomic.h>`.
- **A shared libpython.** `libpython3.15.so` is in `lib32`, as on
  Linux. The standard library stays in `lib/python3.15`. The
  extension modules are linked with libpython: ld32 then reports a
  symbol that IRIX lacks when the module is built, not rld when it is
  imported.
- **Gradual underflow.** IRIX starts each process with the FPU flushing
  subnormal numbers to zero. Python clears that bit at start, so that
  `5e-324` and `sys.float_info.min / 2` work as IEEE 754 says. The
  kernel then emulates the operations on subnormal numbers: right, but
  slow.
- **Threads.** A thread gets 4 MiB of stack instead of the 128 KiB of
  IRIX, which the recursion limits of Python assume. Python asks IRIX
  for 3 kernel entities at start (see the known issues).
- **`-O2`,** not the `-O3` of CPython: gcc 4.7 is old.
- **Not built:** `_hashlib` (LibreSSL lacks `EVP_PBE_scrypt()`;
  `hashlib` uses the HACL* code of CPython, but has no `pbkdf2_hmac()`
  nor `scrypt()`), `dbm.gnu` (no GDBM), `_uuid` (the `uuid` module
  works without it), `compression.zstd` (no zstd library).

## The patch

`python-3.15.3-irix.patch`. Each change is marked "brimbelle" in a
comment.

| Area | What it does |
|---|---|
| Build | No `_XOPEN_SOURCE` nor `_POSIX_C_SOURCE`, which hide most of IRIX. The atomics of gcc 4.7. `__thread` for `_Thread_local`. No visibility attributes. Constant `INFINITY` and `NAN`: the IRIX ones are variables. The C99 `wcstok()`. The `_C` macro of the IRIX `<ctype.h>`. |
| The IRIX printf | It crashes on `%zu`, `%td` and `%jd`. The core rewrites them before it calls libc, and uses the C99 `_xpg5_vsnprintf()`. |
| Missing functions | `setenv()` and `unsetenv()`, over `putenv()`. `time.monotonic()` reads `CLOCK_SGI_CYCLE`, the hardware counter, as IRIX has no `CLOCK_MONOTONIC`. `os.cpu_count()` from `_SC_NPROC_ONLN`. |
| Wrong results | The IRIX `fma()` gives wrong results: `math.fma()` uses that of musl. `fmod(10, 1)` gives `-0.0`, where C99 wants the sign of x. `atan2()`, `erf()` and `erfc()` set `errno` on correct results: `math.atan2(0, 0)` and `cmath.phase(0)` raised `ValueError`. |
| Files and terminals | `os.set_blocking()` with `fcntl()`: `FIONBIO` does nothing to an IRIX pipe. `os.openpty()` with `O_NOCTTY`. `pty.fork()` without `TIOCSCTTY`. |
| Signals and stacks | `faulthandler` gives `sigaltstack()` the top of the stack, as IRIX wants: given the start, the handler wrote into the heap. |
| multiprocessing | A named semaphore and a shared memory object of IRIX are files, and their names paths. `/mp-xxxxxxxx` would be in the root directory: they go to `$TMPDIR`. |
| Sockets | `sendmsg()` and `recvmsg()` with the XPG5 `struct msghdr`, for ancillary data and `SCM_RIGHTS`. `sendmsg()` refuses a short `SCM_RIGHTS` item, which panics the IRIX kernel. |
| Python | The REPL reads the terminfo of brim_ncurses. The tests know that the C locale of IRIX is ISO 8859-1. The parser tests link with the options of ld32. |

**A bug of CPython, not of IRIX.** The HACL* code swaps the bytes of
64-bit words wrongly on a big-endian system without `<endian.h>`: MD5,
SHA-3, SHAKE and BLAKE2 gave wrong digests, and so did `hmac`,
`uuid.uuid3()` and the CRAM-MD5 login of `imaplib`. The patch fixes
`lowstar_endianness.h`.

## Tests

The CPython test suite (`python -m test -u all,-network,-urlfetch,-gui`),
on the final build, December 2026:

| Test files | Passed | Failed | Skipped | No resource |
|---:|---:|---:|---:|---:|
| 561 | 422 | 43 | 88 | 8 |

That is 50257 tests, 151 of them failed. 79 of the skipped files are
for other systems (Windows, macOS) or tools (gdb). The release notes
explain each failure. By cause:

- **The IRIX libc and kernel:** IPv6 ancillary data, times to the
  microsecond only (no `utimensat()`), paths longer than 1024 bytes,
  the 32-bit `time_t`, the IRIX `strftime()` and locales, a few
  terminal and signal functions.
- **Threads and processes:** some `multiprocessing` and `asyncio`
  tests time out or fail. After many tests in the same process,
  `fork()` fails with `EAGAIN`, for a reason not found.
- **Too slow at 400 MHz** for the 30 minutes allowed to a test file:
  the stress tests of `math` and `statistics`, and `test_pdb`.
- **Tools and LibreSSL:** `test_ssl` expects OpenSSL 1.1.1 or later
  (TLS works: pip uses https). `test_cext` builds with each `-std`, and
  gcc 4.7 lacks some. `freeze` expects `make` to be GNU make.

## Known issues

- **Threads.** IRIX pthreads are M:N. With two threads or more that
  compute in Python, another thread may wait for the GIL for seconds,
  and so may Ctrl-C. `pthread_setconcurrency(3)` makes this rarer, and
  a larger switch interval, `sys.setswitchinterval(0.05)`, avoided the
  hang in the measures made. Threads that
  mostly wait (files, sockets, subprocesses, asyncio) are not
  concerned. To compute in parallel, use processes.
- **A kernel panic.** IRIX 6.5.30 panics when `sendmsg()` gets a short
  `SCM_RIGHTS` item on a Unix socket, which any user can send.
  `socket.sendmsg()` refuses such an item. C code or `ctypes` can still
  send one.
- `time_t` is 32 bits in n32: the time functions raise `OverflowError`
  after 2038-01-19.
- A program killed before its end leaves its `multiprocessing`
  semaphores and shared memory (`mp-*`, `psm_*`) in `$TMPDIR`.

## Rebuilding

On IRIX 6.5.30 with brim_gcc and the Brimwares (bash, gmake, xz; the
libraries listed in the release notes), from the root of this
repository:

```
sh pkg/brim_python3/build.sh            # build, install into stage/brim_python3
CHECK=1 sh pkg/brim_python3/build.sh    # the same, with the test suite (about 10 hours)
sh tools/mkdist.sh brim_python3         # check the stage, make the tardist
```

## License

Python is under the PSF License Agreement. The `fma()` of musl in the
patch is (C) 2005-2020 Rich Felker et al., MIT license.
