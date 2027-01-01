# OpenBSD 8.0 PF on IRIX 6.5.30 (IP30): the port

PF, the packet filter of OpenBSD 8.0, as a loadable module for the
64-bit IRIX 6.5.30 kernel of the Octane (IP30), with its pfctl. It is
packaged as [brim_pf](../pkg/brim_pf/): the release notes there tell how
to install and use it. This page is the log of the port, step by step.

    sh irix/build.sh                   # the module objects, in build/obj
    ld -64 -r -o build/pf.o build/obj/*.o
    sh irix/pfctl/build.sh             # pfctl, in build/pfctl
    sh irix/pfctl/layout.sh            # module and pfctl agree on the ioctls

Pristine sources: `upstream/openbsd-8.0/` (import commit dfa48e2).
Prototype and contract of the hooks: `proto/NOTES.md`. Principle: **change
the OpenBSD code only where it cannot be avoided**; everything else goes
through compatibility headers (`irix/include/`) and a layer,
`irix/pf_irix.c`, so that later OpenBSD releases can be taken up.

Size: kernel ≈ 23,700 lines once the missing options are removed (pf.c
9,200, pf_ioctl 4,600, pf_table 2,900, pf_norm 1,700, pf_lb, pf_if,
pf_osfp, pf_ruleset, pf_syncookies, pfvar.h 2,000, pfvar_priv.h 700);
pfctl ≈ 11,000 lines + parse.y.

## Interception points (found in step 2)

| Direction | Point | PF |
|---|---|---|
| IPv4 input | `ipf_process(m, if_index, IPF_IN)` | `pf_test(AF_INET, PF_IN, …)`; NULL = refused (m_freem done) |
| IPv6 input | netproc table, `network_input_setup(AF_INET6, f)` → `ip6_input(m, arg)` | `pf_test(AF_INET6, PF_IN, …)` on the packet after `ifh_hdrlen` |
| v4+v6 output | wrapper of `ifp->if_output` (offset 104) | `pf_test(af, PF_OUT, …)`; refused = m_freem + EACCES |
| output (ipf_process OUT) | ignored | sees only ICMP, already seen by if_output |

Interfaces added later are wrapped by polling (itimeout) and at each ioctl.

## OpenBSD functions IRIX lacks, and what replaces them

| OpenBSD | IRIX / decision |
|---|---|
| `NPFLOG`, `NPFSYNC`, `NPFLOW`, `NCARP`, `NBPFILTER`, `NKSTAT` | 0 (their `#if` blocks removed outright); pflog to be replaced later by a device of our own |
| `pool_init/get/put`, `pool_sethardlimit` | `kmem_zone_init/alloc/zalloc/free` (KM_NOSLEEP in the packet path); limits counted in the wrapper |
| `malloc/mallocarray/free(p, type, size)` | `kmem_alloc/kmem_zalloc/kmem_free(p, size)` |
| `mtx_*`, `pc_*` (pclock), `smr_*` | IRIX spin locks (`mutex_spinlock`); smr = nothing, under a lock |
| `rw_*`, `PF_LOCK`, `NET_LOCK` | `mrlock`; NET_LOCK = a lock of PF's own (ioctls write, packets read); confirmed by v4 (hooks at spl0, sleeping allowed) |
| `timeout_*`, `task_*` | a kernel thread of the module (`pftask`, `sthread_create`) runs timeouts and tasks; the `itimeout` handler only queues and wakes it (`sv_signal`) |
| `refcnt_*`, `atomic_*`, `counters_*`, `cpumem_*` | `atomicAddInt/Long`, `__compare_and_swap`; plain counters (1 CPU on the Octane tested, atomic anyway) |
| `getuptime`, `gettime`, `getnsecuptime`, `nanouptime`… | `lbolt/HZ`, `time`, `nanotime`, `microtime` |
| `arc4random*` | the Yarrow generator of the IRIX kernel (`read_random`, signature to confirm) |
| `SipHash24`, `SHA512`, `MD5` | OpenBSD `sys/crypto` files, embedded |
| `rn_*` (radix of the tables) | OpenBSD `sys/net/radix.c`, embedded, **renamed `pf_rn_*`** (the `rn_*` of the IRIX kernel have other signatures) |
| `strlcpy`, `strlcat`, `strnlen` | OpenBSD `sys/lib/libkern`, embedded |
| `m_copyback`, `m_copydata`, `m_getptr`, `m_split`, `m_copym`, `m_dup_pkt`, `m_tag_*`, `m_calchdrlen`… | written in the layer (IRIX has `m_pullup`, `m_cat`, `m_adj`, `m_length`, `m_copy`) |
| `m_pkthdr.len` | `m_length()` |
| `m_pkthdr.pf.*` (flags, tag, statekey, prio, qid, delay, routed, inp) | no packet header on IRIX: a `pf_mtag` structure kept aside while the hook runs; statekey and inp links dropped (PF falls back to the lookup); `tag`/`tagged` valid within one pass |
| `m_pkthdr.csum_flags` (`M_TCP_CSUM_OUT`…) | `M_CKSUMMED`: on output = the card computes everything (field 0xffff), do not fix up; on input = already checked |
| `ph_rtableid`, `rdomain`, `rtable_*` | 0 everywhere (no routing domains on IRIX) |
| `ifp->if_xname`, `if_pf_kif`, `if_groups`, `if_addrhook_*` | name built (`if_name`+`if_unit`), table by `if_index`, groups made up (`all`, `lo`, `egress`), addresses polled |
| `if_get/if_put` | `ifindex2ifnet[]` |
| `in_pcblookup*`, `inp_pf_sk` (`user`/`group` rules, socket link) | IRIX `in_pcblookupx` on `tcb`/`udb`; the socket ↔ state link kept aside by the layer |
| `route-to`, `reply-to`, `dup-to`, `af-to`, `divert-to`, `queue` | refused at first (pfctl loads the rules, the ioctl answers EOPNOTSUPP); route-to later through the original `if_output` |
| `sysctl_*`, `kstat_*` | removed |
| `copyin/copyout` | the same |
| `/dev/pf` ioctls | hwgraph character driver `/hw/pf` (+ a `/dev/pf` link for root to make); IRIX encodes only 8 bits of size (`IOCPARM_MASK 0xff`) and copies nothing: a copy per command with the real size |

## pfctl

- **Built with -64**: PF's ioctl structures hold pointers and `long`s,
  and the IP30 kernel is 64-bit; an n32 pfctl would not agree with it.
  Dependencies: the 64-bit IRIX libc and libm (`/usr/lib64`), nothing of
  brimbelle.
- Missing from the IRIX libc: `err/warn…`, `strtonum`, `reallocarray`,
  `strndup`, `strsep`, `inet_net_pton`, `MD5*` (OpenBSD sources
  imported), `asprintf/vasprintf` (to rewrite on vsnprintf, beware of
  `snprintf(NULL,0) = -1`), `arc4random` (read `/dev/urandom`, which
  exists), `getifaddrs` (to write with `SIOCGIFCONF`). `strlcpy/strlcat`,
  `getaddrinfo`, `if_nametoindex` exist. `sysctl` exists but with other
  MIBs: its 3 uses are to be replaced.

## Compiler

MIPSpro c99, options of `Makefile.kernloadio` for IP30 (see
`proto/build.sh`). First run the detectors of `tools/mipspro` (designated
initializers of arrays of aggregates, `!(bool)`, anonymous members, [0]
arrays, stale members at -O2…) on the imported code, then `MAKEFLAGS=-k`
to see every refusal in one pass. The kernel sprintf knows neither
precision nor width, and reads `int`s past the 8th argument wrong: pass
`long`s. `lbolt` is a 32-bit `time_t`.

## Unknowns to clear on the way

1. ~~Calling context of the hooks~~ — **cleared (v4, 1/1/2027)**: always
   spl0, kernel stack, from netproc xthreads, uthreads or sthreads
   (proto/NOTES.md). PF_LOCK and `rwlock` → `mrlock`; OpenBSD `mutex` →
   spin locks.
2. ~~Signature of `read_random`~~ — **cleared**: `u_int read_random(void
   *buf, u_int count)` (Yarrow of rand.a, as in FreeBSD).
3. Does the IOC3 card recompute the checksum from the rewritten
   addresses (NAT)?
4. A safe load/unload order with states in memory (kmem zones to free).

## Step 3a: status (1/1/2027)

The 9 files of PF (`pf`, `pf_if`, `pf_ioctl`, `pf_lb`, `pf_norm`,
`pf_osfp`, `pf_ruleset`, `pf_syncookies`, `pf_table`) **compile with
MIPSpro** (c99, IP30 kernel options, pf.c at -O1), with no implicit
declaration and no macro clash; 64 → 32-bit conversion warnings remain,
as on OpenBSD LP64. Nothing is linked yet: the `pf_irix_*`, `pf_m_*`,
`pf_mtx_*`, `pf_rw_*`, `pf_pool_*`, `pf_timeout_*`… functions are
declared, to be written in 3c.

    sh irix/build.sh [file ...]   # logs in build/log, objects in build/obj

Layout:

- `upstream/` stays pristine. `irix/transform.pl` copies it into
  `build/src`: members missing from the IRIX structures rewritten as
  macros (`m->m_pkthdr` → `PF_PKTHDR(m)`, `ifp->if_xname`, `if_pf_kif`,
  `if_groups`, `inp_pf_sk`, `rt_ifidx`, `rt_labelid`,
  `so_euid/egid/cpid`), `m_data` → `m_off`/`mtod`, GNU variadic macros →
  C99, the loop over the addresses of an interface, the identity of the
  ioctl caller.
- `irix/include/`: `pf_compat.h` (OpenBSD kernel: cdefs, KASSERT, bool =
  `_Bool`, time, randomness, atomics, packet header), `pf_irix_net.h`
  (network stack: missing TCP/ICMP constants, sockaddr, routes, PCBs,
  output, checksums), shadows of `sys/` (mutex, rwlock, timeout, pool,
  percpu, pclock, refcnt, malloc…) and of `net/`, `netinet/`.
- `irix/guards.txt` + `mkguards.sh`: guarded shadows of the IRIX headers
  **without an include guard** (`ip_icmp.h`, `udp.h`, `tcp_var.h`,
  `if_types.h`, `sys/stream.h`…).

Decisions made on the way:

- **sockaddr without a length byte** on IRIX (4.3BSD layout, 16-bit
  family): the radix keys of PF's tables use the `sockaddr_in_new` /
  `sockaddr_in6_new` layouts IRIX declares for its routing sockets; the
  addresses given to IRIX (`rtalloc`) stay in the IRIX format (the
  `->sin_len =` are removed).
- `malloc`/`free`: the IRIX `sys/stream.h` defines them (kern_malloc);
  the `sys/malloc.h` shadow includes it first, then replaces them with
  `pf_malloc`/`pf_free`.
- `log()`: the one of the IRIX kernel (same prototype, in
  `netinet/ip6_var.h`).
- `ip_send`/`ip6_send` (RST, syncookies) are called with PF's locks
  held: queued for the `pftask` thread, otherwise `ip_output` →
  `if_output` → `pf_test` would deadlock.
- Route labels (`rtlabel`): refused (EBUSY when the rule is loaded);
  routing domains: 0; multipath: no; `queue`: `ifq_attach` does nothing.
- `user`/`group` rules: IRIX `in_pcblookupx` on `tcb`/`udb` (one table
  per protocol, v4 and v6); uid/gid/pid read from the socket by the
  layer.
- `IN6_IS_SCOPE_EMBED` kept as in OpenBSD: **to check** whether IRIX
  stores the interface index in bytes 2-3 of link-local addresses (KAME)
  internally.
- OpenBSD sources to add for the link: `netinet/in4_cksum.c`,
  `netinet6/in6_cksum.c`, `netinet/inet_nat64.c`, `net/radix.c`
  (renamed), `crypto/` (md5, sha2, siphash), `lib/libkern` (strl*,
  strnlen).

## Step 3b: MIPSpro detectors (1/1/2027)

The detectors of `tools/mipspro` run on the transformed copies
(`build/src`) and on `irix/include`: all clean except
`findstalemember` (bug 7) on pf.c lines 8491 and 8523 (`pd.dir`,
pf_test) → pf.c built at -O1 (build.sh). Bug 1: no array of aggregates
with designators (only three `{ .member = ... }` initializers of a single
automatic structure in pf_ioctl.c, not affected). Bug 2 (`!(bool)`):
nothing. To run again on the `pf_irix_*.c` files of 3c.

## Step 3c: the module (1/1/2027)

`sh irix/build.sh` compiles 25 files (PF, radix renamed `pf_rn_*`,
md5/sha2/siphash, strl*/strnlen, in4/in6_cksum, inet_nat64, subr_tree,
the `pf_irix*.c` layer); `ld -64 -r -o build/pf.o build/obj/*.o`: 86
imported symbols, all in `re/unix.syms`, no symbol of the module
duplicating one of the kernel. MIPSpro detectors clean on the new files.

- Module: prefix `pfdev` (`ml ld -v -c build/pf.o -p pfdev`), `/hw/pf`
  mode 0600, PF loaded **disabled** (`pfctl -e`). Unloaded with two
  `ml unld`, PF stopped (`pfctl -d`); the memory of the remaining rules
  and states is not given back (reported).
- ioctls: OpenBSD encoding (`pf_ioccom.h`, size on 13 bits; IRIX keeps
  only 8, the DIOC* would have been truncated), command widened
  `(u_long)(u_int)cmd`, 64-bit callers only (`EINVAL` otherwise). A single
  minor: IRIX calls close only at the last close.
- Hooks: `ipf_process` on input only (all output goes through
  `if_output`), the IPv6 netproc table (the `ifheader` removed, then put
  back around `pf_test`), `if_output` (family read in the packet).
  NET_LOCK shared around `pf_test`, released before the packet goes on.
  `ip_sum` recomputed on output after `pf_test` (IRIX computes it before
  `if_output`). "Extended" mbufs: refused while PF runs (counter).
- What PF sends (RST, syncookies, ICMP errors, route-to): a queue drained
  by `pftask`, packets marked `PF_IRIX_M_GENERATED` (0x80 of `m_flags`)
  or sent by `pftask` (`pf_irix_sender`, the ICMP errors IRIX builds):
  not filtered again.
- Not yet: IPv6 output (7th argument of `ip6_output`), af-to,
  fragmentation for route-to, `delay`, `queue`, user/group rules,
  `IN6_IS_SCOPE_EMBED` to check, packets held by ARP filtered again when
  they leave.
- `tcp_iss`: the IRIX `netinet/tcp_seq.h` *defines* it; a shadow renames
  it and declares the real one `extern` (pf_tcp_iss reads it).

## Step 3d: pfctl (1/1/2027)

`sh irix/pfctl/build.sh` (after `sh irix/build.sh`): the pfctl of OpenBSD
8.0 in `-64`, MIPSpro c99 -O2, 27 files, the IRIX libc and libgen only →
`build/pfctl/pfctl`. parse.y through bison -y (at build time only).
MIPSpro detectors clean.

- User headers: `irix/pfctl/include` (pfvar.h finds its own
  `pf_irix_net.h` there), guarded shadows of `netinet/*.h`, a
  `sys/types.h` that adds the OpenBSD types and macros (MIPSpro ignores
  `-include`); constants shared with the module in
  `irix/include/pf_netconst.h`; the shared ioctl encoding
  (`pf_ioccom.h`).
- **Agreement of the structures**: `sh irix/pfctl/layout.sh` compiles
  `layout.c` (generated from pfvar.h: the sizeof of each shared structure
  and ioctl argument, the offsetof of their members) with the options of
  the module and with those of pfctl, and compares them with `nm`:
  **603 checks, full agreement** (pfioc_rule 3432 bytes, time_t 4,
  sa_family_t 2).
- `compat.c`: asprintf (a truncated IRIX vsnprintf = bytes written),
  arc4random on /dev/urandom, fgetln, freezero,
  uid_from_user/gid_from_group, sysctl (clusters, memory through sysmp,
  rtable 0 only), CLOCK_BOOTTIME through times() (= lbolt, 32-bit
  unsigned), **getifaddrs**: interfaces through if_nameindex, addresses
  through the alias enumerations `SIOCLIFADDR`/`SIOCLIFADDR6` (family to
  fill in ifra_addr; the answer to cookie -1 is empty) —
  SIOCGIFCONF/SIOCGIFCONF6 give only one address per interface;
  `sdl_index` filled in (it was 0, and pfctl attached ef0 to the rules
  without an interface).
- Transformation (`irix/pfctl/transform.pl`): sin_len/ss_len,
  prototypes with `u_int8_t` for a family (the IRIX sa_family_t = 16
  bits), GNU variadic macros, `/dev/pf` → `/hw/pf`, `/etc/pf.os` →
  `/usr/brimbelle/etc/pf.os` (imported into upstream/openbsd-8.0/etc).
- Not yet: interface groups in pfctl (`SIOCGIFGMEMB` → ENOTTY: `egress`,
  `all` not known to the parser), routing tables other than 0, queues.

## Step 3e: tests (1/1/2027)

- 19:50: **panic** at the first activation (`pfctl -f
  tests/pass-all.conf -e`): "non-M_PKTHDR is passed to pf_test".
  M_PKTHDR is 0 on IRIX, so the check of pf_test failed on every packet.
  Neutralized by transform.pl; build.sh refuses any other test of
  M_PKTHDR (3c761cc). Dump: /var/adm/crash/vmcore.1.
- 20:00: module loaded again, **PF on with `pass all`**: after 38 s, 329
  lookups, 244 matches, 9 states (UDP on lo0, outgoing IPv4 TCP up to
  TIME_WAIT, incoming ICMPv6 from the router), no error counter. From
  the Octane: ping, HTTPS over IPv4 and IPv6, DNS (host, dig), ssh: all pass.
  (The IRIX `nslookup` fails, unrelated to PF: the router has no reverse
  name.)
- 20:15: `tests/block-test.conf` loaded (PF on), checked from
  198.51.100.100 (curl): port 111 (portmapper listening) **refused in 6-7
  ms** every time: an RST sent by PF through the pftask queue; port
  6000: **SYN dropped**, timeout (4 s); port 22: unchanged. Clean log.
- IPv6 output written (pf-new.o, not loaded yet): ip6_send (RST) and
  icmp6_error go through the pftask queue to the IRIX functions. The 7th
  argument of the IRIX ip6_output is the offset of the checksum in the
  transport header, for ip6_output to compute it (TCP 16, UDP 6, ICMPv6
  2 in its own callers, read in ipv6.a); -1: none, PF's packets carry
  theirs. icmp6_reflect checks for a NULL ifp; it is given the input
  interface.
- No reassembly on output (transform.pl, both gates of pf_norm.c): on
  IRIX, the if_output hook sees the fragments already cut by
  ip_output/ip6_output; a reassembled packet would reach the driver
  larger than the MTU. The module loaded on 1/1 at 20:00 does not have
  it yet (limited risk: NFS over TCP, 0 fragment sent).
- 20:20, first reading (19 min 33 s on): 145 states created, 140
  removed, 5 current (purge OK, PF's clock right); no error counter
  except **short 12** (≈ 1 / 100 s). Not the ICMP errors of IRIX (port
  unreachable received 3 times out of 3 from the network). Diagnosis
  added: REASON_SET records reason, file and line (transform.pl); with
  `pfctl -x notice`, pfdev_filter logs every drop not caused by a rule
  (line of PF, interface, direction, length, first 48 bytes), at most 64
  times per load.
- 20:27, pf-new.o loaded with tables-norm-v6.conf and `-x notice`: port
  111 open (not in <probe>), 6000 dropped, ssh OK (scrub max-mss).
  **IPv6 RST OK** (curl -6 http: immediate refusal, https: 200).
  **Reassembly OK**: 4000 bytes of UDP in 3 fragments, IRIX sees 0
  fragment and answers "port unreachable" to the whole datagram.
  **ICMPv6 from PF: unusable**: send() returns EACCES (hook, as on
  OpenBSD), the ICMPv6 is sent but PF judges it "ICMP error message too
  short (ip6)" on its way back (a "short" too), passed by pass all; the
  socket receives nothing. The diagnosis only saw drops: it now keeps
  the first reason other than "match", passed or not, 96 bytes
  (build/pf-diag.o).
- 20:37, **tables OK**: -T add 198.51.100.100 → port 111 refused 2 s
  later, -T delete → open again 1 s later (probe every 2 s from the
  network).
- 20:39, pf-diag.o: the "too short" do not happen again (neither curl
  -6, nor dig, nor python); origin of the 3 of 20:27 unknown. ICMPv6:
  even IRIX alone does not deliver its own IPv6 "port unreachable" to a
  connected UDP socket (::1 and global address), while IPv4 works
  (127.0.0.1). **Confirmed with PF off** (20:41:58-20:42:28,
  tests/icmp6-self.py: nothing received either): a limit of the IRIX
  IPv6 stack, not of PF. `return-icmp6` is sent but has no visible
  effect for the UDP applications of the Octane; prefer `block return` (RST)
  for TCP, or `block drop`, over IPv6. "pf: pf: stopped": as is in
  OpenBSD (PF_DEBUGNAME + message), kept.
- 20:50, NAT/route-to preparation: **two routing defects fixed before
  any test**. rtisvalid(NULL) dereferenced (a panic on route-to without
  a route); the IRIX rtalloc1() wants route_lock held for access (it
  promotes it to clone) and rtfree() held for update (two panic() in
  route.o): pf_irix_rtalloc takes ROUTE_RDLOCK, rtfree becomes
  rtfree_needlock. ip_output releases route_lock before if_output,
  ip_input does not take it (bsd.a disassembled); pf_test releases
  PF_LOCK before pf_route. Object build/pf-nat.o. Tests:
  tests/nat-route.conf, tests/nat-route-check.sh (on the Octane). The
  machine driving the tests is behind a NAT: the Octane cannot reach it, so no
  outside witness.
- 20:53, **panic no. 2** at `pfctl -f tests/nat-route.conf` (the doas
  log had no time to write it; analysis.2 in /var/adm/crash): pfioctl →
  pf_addr_setup → pfi_dynaddr_setup → pfi_kif_update →
  pfi_dynaddr_update → pfr_dynaddr_update → pf_rn_walktree →
  **pfr_walktree**, "Read Address Error" at ke + 0x64. The IRIX `struct
  in6_addr` contains `__uint64_t u6_addr64[2]`: `struct pf_addr` is
  aligned on 8 (4 on OpenBSD) and MIPSpro copies it with ld/sd;
  `*SUNION2PF(&ke->pfrke_sa, AF_INET)` points to sin_addr, offset 4.
  First resolution of a dynamic address `(ef0)` in the kernel. Fixed:
  the 4 copies go through bcopy (transform.pl), build.sh refuses `=
  *SUNION2PF`; no other copy of pf_addr from an unaligned pointer
  (PF_ACPY copies 32-bit words), only IN6_PREFIX64 reads s6_addr64
  (unused). Checked in the disassembly. build/pf-dyn.o.
- 22:48, pf-dyn.o + tests/nat-route.conf (`(ef0)`): **no panic,
  everything passes**. NAT of TCP (https 200), UDP (dig through the
  router), ICMP (ping 3/3); rdr-to 2222 → ssh (banner) and **2223 →
  127.0.0.1:22 too** (IRIX accepts loopback traffic that came in by ef0);
  route-to through the router: http 200; route-to to .250: failure and
  `198.51.100.250 (incomplete)` in arp -a; reply-to to .251: connection
  to the portmapper timed out, `.251 (incomplete)`. `pfctl -s states`:
  443 26732 → **61044**, DNS 26746 → **61115** (ranges kept, UDP reply
  back); route-to shown as `{198.51.100.1}` and `{198.51.100.250}`.
  **Step 3e: the functions are tested, the long-run test remains.**
- 23:00, `etc/pf.conf.octane` (ping and ssh from the local network over
  v4/v6, ND/RA/MLD, DHCP from the router, everything out). `proto icmp6`
  was refused: the IRIX /etc/protocols names 58 "ipv6-icmp", alias
  "ICMP6" (case matters); pfctl falls back on the OpenBSD names
  (pf_irix_getprotobyname, compat.c). layout.sh: 603, in agreement.
- Ready: tests/tables-norm-v6.conf (table <probe>, scrub max-mss,
  reassembly, outgoing RST and ICMPv6) and tests/frag-send.pl (UDP
  datagrams of 4000 bytes).
- Left to test at that point: long run (purge of the states, expiry),
  tables, blocked IPv6 (block return over IPv6 sent nothing: IPv6 output
  not written yet), normalization and fragments, route-to.

## Steps

- **3a** compatibility headers + stubs: get each PF file to compile
  (without linking) with MIPSpro.
- **3b** MIPSpro detectors and fixes.
- **3c** `pf_irix.c`: init/unload, hooks → `pf_test`, `/hw/pf` and
  ioctls. First load with `pass all`, then `block` on a test port.
- **3d** pfctl -64 and its libc compatibility.
- **3e** tests: `pfctl -si/-sr/-ss`, rules, states (TCP, UDP, ICMP,
  IPv6), tables, normalization and fragments, then NAT/rdr, logging,
  route-to.
- **3f** brimbelle package (`brim_pf`), man pages, init script.

## Step 3f: brim_pf, and the panic at boot (1/1/2027)

- brim_pf 8.0-1 installed and turned on (rules of `etc/pf.conf.octane`): a
  panic at every boot (analysis.3: `pftask` → IRIX `icmp_error` →
  `in_broadcast`, TLB miss). The 4th argument of the IRIX `icmp_error`
  is the receiving interface, read for any unicast destination; the
  module passed NULL. Never seen before: `block return` had only been
  tried with TCP (RST) and over IPv6; the first UDP IPv4 "port
  unreachable" (a packet from the local network at boot) was enough.
  Fixed in two steps: 0fb60e0 (the interface of the packet, otherwise the
  error is dropped and counted), then 2aa9b70 (the copy `pf_send_icmp`
  makes with `m_copym` inherits `ph_ifidx`).
- Checked with `build/pf-icmp2.o`: 200/200 UDP refusals from the local
  network, TCP refusals in 6–8 ms, ssh, HTTPS over v4/v6, NFS over TCP
  (4 shares, 41 MB read), no message.
- Turning on rules that keep state cuts the TCP connections open before
  `pfctl -e` (no state: RST by `block return`), as on OpenBSD; NFS
  reconnects.
- 8.0-2 at boot: PF turned on by S31brim_pf AFTER the NFS mounts started
  by S30network; their TCP connections, without state, stayed silent
  (the replies of the NFS server, RST included, blocked on input: the
  client retransmits until TCP gives up). 8.0-3: S29brim_pf (before the
  network, as OpenBSD does before netstart) and K41brim_pf (after the
  network is stopped). Likewise, `restart` (unloading) loses the
  states: prefer `reload`.
