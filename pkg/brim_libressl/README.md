# brim_libressl: LibreSSL 4.4.1 for IRIX 6.5

[LibreSSL](https://www.libressl.org/) 4.4.1, the TLS library of the
OpenBSD project, for IRIX 6.5.30. It gives the shared libraries
`libcrypto`, `libssl` and `libtls`, the `openssl` and `ocspcheck` tools,
and a set of CA certificates in `/usr/brimbelle/etc/ssl/cert.pem`.

It is the TLS of the Brimwares: [brim_openssh](../brim_openssh/),
[brim_curl](../brim_curl/), [brim_wget](../brim_wget/),
[brim_netsurf](../brim_netsurf/) and the `ssl` module of
[brim_python3](../brim_python3/) use it.

The release notes, [brim_libressl.txt](brim_libressl.txt), give every
detail: installation, configure line, patches and tests. This page
explains how the port was made, and why.

## Where the port comes from

This package is built on Mattieu's own IRIX port of LibreSSL 4.4.1,
made with the gcc 4.7.1 of Nekoware before the Brimwares: static
libraries in `/usr/local`, for his port of OpenSSH. That port did the
work on the system: random numbers from `/dev/urandom`, the missing
`MAP_ANON`, the byte order macros, the `%zu` of a few messages.

The Brimwares made it a package:

1. **4.4.1-1, December 11.** Shared libraries in `/usr/brimbelle`,
   with new sonames. Public headers that MIPSpro programs can include.
   Still built by the gcc of Nekoware.
2. **4.4.1-2, December 16.** Built by brim_gcc 4.7.4, with the bash,
   sed and gmake of the Brimwares: nothing of Nekoware at build time.
   Every file uses the `errno` of the thread. The `%zu` that was left
   in `ocspcheck`, `openssl passwd` and two tests is fixed.

## The choices

- **GCC 4.7, not MIPSpro.** MIPSpro 7.4.4m puts C99 designated
  initializers at the wrong place in arrays of structures with gaps,
  without a diagnostic. LibreSSL uses them: built with MIPSpro,
  Ed25519 signatures and the TLS 1.3 handshake table come out wrong.
  libgcc is static, so nothing of gcc is needed at run time.
- **Usable from MIPSpro.** Programs built by MIPSpro link with these
  libraries: the public headers lose their `__attribute__` under
  MIPSpro.
- **Shared libraries with their own sonames** (`libcrypto.so.58`,
  `libssl.so.61`, `libtls.so.34`), in `/usr/brimbelle/lib32`. They do
  not conflict with an OpenSSL of IRIX, Nekoware or `/usr/local`, and
  find each other by their run path: no `LD_LIBRARYN32_PATH` needed.
- **The errno of the thread.** `-D_SGI_MP_SOURCE` in every file. IRIX
  keeps a global `errno` and one for each thread, and only the files
  that include `<pthread.h>` used the latter: in 4.4.1-1, the libraries
  used both. The build checks that no object uses the global one.
- **No assembly** (`--disable-asm`): LibreSSL has none for MIPS.
- **`openssl` and `ocspcheck`** are linked with the library objects,
  as upstream builds them.

## The patches

| Patch | What it does |
|---|---|
| `libressl-4.4.1-irix.patch` | `arc4random` and `getentropy()` on `/dev/urandom` (`arc4random_irix.h`, new). `mmap` of `/dev/zero` where `MAP_ANON` is missing. `htobe64` and the other byte order macros. No `%zu`, which the IRIX printf does not know, in the messages of the library, of `openssl` and of `ocspcheck`, nor in two tests. `isspace()` given an `unsigned char` in `openssl req`. `nc` is not built (not portable to IRIX). |
| `libressl-4.4.1-mipspro-headers.patch` | No `__attribute__` in `opensslfeatures.h` when MIPSpro compiles. |

The `%zu` of `ocspcheck` broke its requests. For `%zu`, the IRIX
`vsnprintf()` fills the rest of the buffer with spaces and drops the
rest of the format: the POST requests of 4.4.1-1 had neither a length
nor an end of header.

## Tests

`gmake check`: 144 tests, 139 passed, 4 expected failures, 1 failure.

- `asn1time_small` and `rfc5280time_small` are expected to fail with a
  32-bit `time_t`: dates after January 2038 cannot be represented.
- `x509_callbacks` and `x509_verify` are expected to fail upstream too.
- `explicit_bzero` fails: the test expects `SS_ONSTACK` while a signal
  handler runs on an alternate stack, which IRIX does not set.
  `explicit_bzero()` itself is not at fault.

## Known issues

- `time_t` is 32 bits: certificates valid after 2038-01-19 are handled
  as expiring then.
- `cert.pem` is replaced on update; a copy you changed is kept as
  `cert.pem.O`.

## Rebuilding

On IRIX 6.5.30 with brim_gcc and the Brimwares (bash, sed, gmake), from
the root of this repository:

```
sh pkg/brim_libressl/build.sh           # build, install into stage/brim_libressl
CHECK=1 sh pkg/brim_libressl/build.sh   # the same, with the test suite (about 2 hours)
sh tools/mkdist.sh brim_libressl        # check the stage, make the tardist
```

## License

LibreSSL is (C) the OpenBSD project and the OpenSSL and SSLeay authors,
under the OpenSSL and SSLeay licenses, ISC and others (see `COPYING` in
the source).
