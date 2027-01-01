# brim_pf: PF, the packet filter of OpenBSD 8.0, for IRIX 6.5

[PF](https://www.openbsd.org/faq/pf/) of OpenBSD 8.0 as a loadable
kernel module for IRIX 6.5.30 on the Octane (IP30, 64-bit kernel), with
pfctl, a start script and the man pages. Filtering with state, IPv4 and
IPv6, tables, scrub and fragment reassembly, NAT, rdr-to, route-to and
reply-to work; pflog, pfsync, queues, af-to and user rules do not.

The release notes, [brim_pf.txt](brim_pf.txt), give every detail:
installation, writing rules that work at boot, tests and limits.

## Where the package comes from

The port itself is in [pf-irix/](../../pf-irix/) of this repository: the OpenBSD files unchanged
in `upstream/`, the IRIX layer in `irix/` (the kernel functions PF
needs, the IP hooks, the device `/hw/pf`), and its story in
`README.md` (in French). `build.sh` makes `dl/pf-irix-COMMIT.tar.gz`
from `pf-irix/` in a fixed commit of brimbelle and builds from the archive
only, which ships as the source (`brim_pf.opt.src`).

The build stops when the module imports a symbol the running kernel
lacks, when the module and pfctl disagree on the layout of a structure
of the ioctls (`layout.sh`, 603 checks), or when a rule set of the
port's tests no longer parses.
