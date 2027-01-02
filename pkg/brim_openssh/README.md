# brim_openssh: OpenSSH 10.7p2 for IRIX 6.5

[OpenSSH](https://www.openssh.com/) 10.7p2 for IRIX 6.5.30: the client
(`ssh`, `scp`, `sftp`, `ssh-agent`, `ssh-keygen`...) and the server
(`sshd`), with a start script. It speaks the current algorithms,
post-quantum ones included: key exchange with ML-KEM
(`mlkem768x25519-sha256`, the default) or sntrup761, Ed25519 and
ML-DSA host keys, chacha20-poly1305 and AES-GCM. The older RSA, ECDSA,
NIST curves and AES-CTR come from [brim_libressl](../brim_libressl/).

The release notes, [brim_openssh.txt](brim_openssh.txt), give every
detail: installation, setting sshd up, switching from another sshd
without losing access, patches and tests. This page explains how the
port was made, and why.

## Where the port comes from

This package is built on Mattieu's own IRIX port of OpenSSH 10.6p2,
made with the gcc 4.7.1 of Nekoware before the Brimwares. It was
validated on December 5, statically linked with a LibreSSL in
`/usr/local`, and put in service on the Octane.

The Brimwares rebuilt it for `/usr/brimbelle`:

1. **10.6p2-1, December 13.** Built by brim_gcc against the shared
   brim_libressl and brim_zlib, with nothing of Nekoware. A new start
   script, `brim_sshd`, after Mattieu's `/etc/init.d/openssh`. The
   `%zu` of the IRIX printf fixed (see the patches). The regression
   suite of OpenSSH run on IRIX.

2. **10.7p2-1, January 2, 2027.** OpenSSH 10.7, a release with an
   unprecedented number of fixes, several of them in the replacement
   functions IRIX uses (`*printf`, `glob`, `getline`, `setproctitle`).
   sshd now listens on IPv6 too: the IRIX `getnameinfo()` refuses
   `::`, and sshd skipped it (see the patches). Mattieu's
   `auth-passwd` patch is no longer needed: OpenSSH includes
   `<stdlib.h>` there now. Built with `-D_SGI_MP_SOURCE`: 10.6p2-1 mixed
   the global errno with the one of the thread (libpthread comes with
   libcrypto), which a new check of the packaging found.

brim_sshd now serves the Octane on which the Brimwares are built.

## The choices

- **GCC 4.7, not MIPSpro.** In Mattieu's port both compilers worked,
  and the build of gcc tuned for the R12000 was the fastest at
  chacha20-poly1305, the default cipher.
- **The shared LibreSSL** of the Brimwares (`libcrypto.so`), not a
  static copy: a fix to LibreSSL reaches ssh and sshd without
  rebuilding them.
- **Configuration in `/usr/brimbelle/etc/ssh`.** No host key is
  installed. The start script does nothing while the chkconfig flag
  `brim_sshd` is off, as installed. sshd is set up first by hand (the
  `sshd` user, the host keys, `/etc/default/login`): see the release
  notes.
- **A start script that spares the sessions.** `/etc/init.d/brim_sshd`
  makes the missing host keys, checks the configuration (`sshd -t`),
  and keeps its PID in `/var/run/brim_sshd.pid`. `stop` and `restart`
  stop only the master process: the sessions in progress go on. It
  warns when another sshd is enabled too.
- **The IRIX session.** sshd puts each session in a new array session
  and job, and sets its project and its audit records, as the IRIX
  login does.
- **Privilege separation without a sandbox.** IRIX has no sandbox for
  the pre-authentication process (`SANDBOX_NULL`). The privileges are
  still separated: user `sshd`, chroot to `/var/empty`.
- **Not built:** PKCS#11 and FIDO security keys. `ssh-keysign` is
  installed without its setuid bit: it only serves host-based
  authentication, off by default.

## The patches

| Patch | What it fixes |
|---|---|
| `openssh-10.7p2-getnameinfo.patch` | The IRIX `getnameinfo()` refuses the unspecified IPv6 address `::` (`EAI_NONAME`, even with `NI_NUMERICHOST`). sshd writes each listen address as text before opening it: it skipped `::` and listened on IPv4 only, so `ssh -6` was refused. A wrapper in `openbsd-compat/port-irix.c` gives `::` and the port itself, for every program, as OpenSSH does for AIX. |
| `openssh-10.7p2-printf-zu.patch` | The IRIX printf knows no `%zu`: it writes spaces without end, and `snprintf` fills its buffer with them. OpenSSH formats its messages with its own `vsnprintf`, but calls the libc printf directly in a few places: `ssh-keygen -r host -g` printed its own memory, and the `sshbuf_dump` test stopped the unit tests. `%lu` and a cast instead. |
| `openssh-10.7p2-regress-cp.patch` | Tests only: the `scp` and `scp3` tests of 10.7 copy their reference tree with `cp -RL`, and the IRIX `cp` has no `-L`. GNU `tar -h` copies it instead. |

## Tests

The OpenSSH regression suite, run by the build script on IRIX, each
test alone under a watchdog, with the bash of the Brimwares (the IRIX
`/bin/sh` is not POSIX enough):

| Part | Result |
|---|---|
| file-tests | passed |
| unit (12 programs, 885 tests) | passed; `test_utf8` does not run, as IRIX has no UTF-8 locale |
| t-exec (97 tests) | 96 passed, 1 failed (`scp` and `scp3` with the test patch) |

The failure: `key-options` uses an expiry time of 2038-01-01 with a
32-bit `time_t`, and the IRIX `strptime()` refuses any year after 2037.

Parts of some tests are skipped: those that need root (`SUDO`), a
PKCS#11 library, gdb, a host set up for them (host-based
authentication, SSHFP), or the peer of a Unix socket, which IRIX
cannot give.

Against OpenSSH 10.0p2 on x86-64 Linux, connecting through an ssh
tunnel to a test sshd of this build:

- every key exchange, host key type, cipher and MAC that both have:
  right, with the fingerprints shown on IRIX;
- 8 MB sent through ssh with four cipher and MAC pairs: the SHA-256 on
  IRIX is that of the data;
- sftp, scp in SFTP and in SCP mode: the files received are identical;
- a session with a pseudo-terminal, and its exit status.

## Known issues

- IRIX cannot tell who is at the other end of a Unix socket (no
  `getpeereid()`). `ssh-agent` and the `ControlMaster` socket rely on
  the permissions of the socket and of its directory, as on other such
  systems. The agent socket is in `~/.ssh/agent` by default.
- Dates: OpenSSH refuses any date after 2037 written as text
  (`expiry-time`, `ssh-keygen -V`). Relative dates work, and
  certificates valid past 2038 are accepted; their end shows as
  2038-01-19.
- Old sshd defaults are gone: no root login by password
  (`PermitRootLogin prohibit-password`), no DSA keys, no arcfour, CBC
  or MD5. The finite field Diffie-Hellman methods must be enabled with
  `KexAlgorithms`, on both sides, for clients that lack the others.

## Rebuilding

On IRIX 6.5.30 with brim_gcc, brim_libressl, brim_zlib and the
Brimwares (bash, gmake), from the root of this repository:

```
sh pkg/brim_openssh/build.sh           # build, install into stage/brim_openssh
CHECK=1 sh pkg/brim_openssh/build.sh   # the same, with the regression suite
sh tools/mkdist.sh brim_openssh        # check the stage, make the tardist
```

`CHECK_LTESTS="connect ..."` runs only some of the t-exec tests.

## License

OpenSSH is under a BSD-style license (see `LICENCE` in the source).
Some files are under other free licenses listed there.
