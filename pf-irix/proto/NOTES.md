# PF on IRIX — step 2: the `pfproto` prototype

## Contract of the hook (disassembly of /var/sysgen/boot/bsd.a, IRIX 6.5.30)

`struct mbuf *(*ipf_process)(struct mbuf *m, int if_index, int dir)` (netinet/ipfilter.h)

- `ipinit()` sets it to NULL at boot: a module sets it afterwards.
- Input (`ip_input.o`): called after the version and checksum checks of
  the IP header, after `ipfilter_kernel()` (ipfilterd) if `ipfilterflag`,
  before the checks of `ip_len` and reassembly. Arguments: `(m,
  ifp->if_index, IPF_IN)`; `if_index` read at offset 24 of `struct
  ifnet`. NULL returned → a counter is incremented and it returns,
  **without m_freem**: the filter must free. Non-NULL returned → the
  header is read again from the mbuf returned (`m_pullup` if needed): the
  filter may replace the chain.
- Output (`ip_output.o`), two calls: the whole packet, after `ip_sum` is
  computed, just before `if_output`; and **one call per fragment** in the
  fragmentation loop. Arguments: `(m, ifp->if_index, IPF_OUT)`. After the
  call, `ip_dst` is compared with its value before (a rewritten
  destination is foreseen → another path).
- **IPv6 is not hooked**: neither `ip6_input.o` nor `ip6_output.o`
  (ipv6.a) refer to `ipf_process`. Only ip_input.o and ip_output.o of
  bsd.a do. ef0 has a global IPv6 address: a PF plugged in here would
  leave IPv6 unfiltered.
- Useful exported symbols: `ifindex2ifnet` (struct ifnet **), `if_index`
  (int), `ifhead_lock`, `m_freem`, `m_pullup`, `hwgraph_*`, `lbolt`
  (32-bit time_t).
- IRIX mbuf: `mtod` = `m + m_off`, flag `M_CKSUMMED` ("link-level handles
  checksums").

## Results of v1 (loaded on 1/1/2027, id 6)

- index 1 = ef0, index 2 = lo0; **lo0 goes through the hook** (ICMP input
  and output), packets to our own ef0 address included.
- **No outgoing TCP or UDP** reaches the hook, even from an AF_INET socket
  (inet4.pl): `tcp_output` does `if (!(inp_flags & INP_COMPATV4)) return
  tcp6_output(tp)` (inp_flags at offset 108), and `ip6_output` builds the
  IPv4 header of IPv4 packets itself, then calls `if_output` (it imports
  in_cksum, looutput, ifindex2ifnet). On output the hook sees only ICMP
  (and probably raw / routed), fragments included (one call per
  fragment).
- Input: TCP/UDP checksums right on ef0; on lo0 they are not computed
  (M_CKSUMMED, 84 "bad" = the 84 packets of lo0). Ethernet padding:
  ip_len < length of the chain.
- The kernel sprintf ignores `%.8s` (and probably widths).

## Interception points chosen (v2)

- IPv4 input: `ipf_process` (sees everything, lo0 included, after the
  header checks).
- IPv6 input: the `netproc` table by family. `network_input_setup(af, f)`
  (netisr.o, exported) writes `table[af] = f` (29 entries, static
  table). `netproc` calls `table[ifh_af](m, &netproc_data[...])`, m
  starting with a `struct ifheader` {ifp, hdrlen, af (offset 10)}; the
  IP packet is at `ifh_hdrlen`. Registered: ip_input (AF_INET, static,
  not exported), ip6_input (AF_INET6 = 24, exported), if_ether, if_is,
  raw_usrreq. AF_INET6 is replaced by a wrapper that calls `ip6_input`,
  and put back at unload.
- IPv4 and IPv6 output: a wrapper of `ifp->if_output` (offset 104) per
  interface; `looutput` is never compared by address in bsd.a/ipv6.a
  (only a direct `jal looutput` for the multicast loopback of
  ip6_output/ip_mloopback, which therefore escapes the wrapper).

## Results of v2 (loaded on 1/1/2027; v1 unloaded in two steps: OK)

- if_output sees everything: IPv4 TCP/UDP/ICMP on ef0 and lo0, IPv6 on
  ef0 and lo0; the network (ssh included) worked normally. nonip_out=0,
  maxactive=1, badif=0.
- IPv6 input through the netproc table works (ef0 and lo0). First mbuf:
  the TCP header is not always in it (split) → PF will need m_pullup.
- ipf_process on output sees only ICMP, which if_output sees too: PF
  will filter output at if_output only.
- Checksums on output: IPv6 computed in software, right. IPv4 TCP/UDP:
  M_CKSUMMED on almost every packet, and NO right checksum (not even the
  pseudo-header alone); ef0 (flags 0x8415c43) and lo0 (0x8001849) have
  IFF_CKSUM (0x1000) → the card (IOC3) finishes the computation, lo0
  does not. IPv4 header always right. To understand before NAT (v3:
  samples of the field / sum of the data / pseudo-header).

## Results of the drop tests and of v3 (1/1/2027)

- Drop on input in ipf_process (m_freem + NULL): a ping from another
  machine gets no answer, no incident.
- v2 unloaded (if_output and the AF_INET6 table restored): OK, ping
  normal afterwards.
- Drop on output in the if_output wrapper (m_freem + EACCES): ping shows
  "sendto: Permission denied". PF can return EACCES like the ip_output
  of OpenBSD.
- Outgoing IPv4 TCP checksums on ef0 with M_CKSUMMED: the field is
  always 0xffff (one's complement zero); neither a partial sum nor the
  pseudo-header: the driver/IOC3 computes the whole sum when sending.
  lo0 never computes it and its input does not check it. → PF: on
  output, if M_CKSUMMED, do not fix up the checksum (the equivalent of
  M_TCP_CSUM_OUT); to check with NAT that the IOC3 takes the rewritten
  addresses. On input on ef0, M_CKSUMMED = checksum already checked by
  the card, and right.
- Kernel sprintf: ints passed after the 8th argument (on the stack) come
  out with stray high bits; only the low 32 bits are right → pass
  everything as long/%ld.

## Results of v4: calling context (loaded on 1/1/2027 at 17:53, id 6)

Each call is classified by thread type (`curthreadp->k_type`), by spl
(`isspl0`) and by stack (`private.p_kstackflag`). Final reading at
18:21, after ~28 min of traffic (interactive use + observe.sh):

| point | xthread | sthread | uthread | raised spl | stack |
|---|---|---|---|---|---|
| ipf_process (IPv4 input) | 3691 | 2 | 15 | 0 | kernel 3708 |
| netproc table (IPv6 input) | 148 | 0 | 0 | 0 | kernel 148 |
| if_output (v4+v6 output) | 1794 | 6 | 2774 | 0 | kernel 4574 |

No call at a raised spl, none on the interrupt stack: input comes from
the netproc threads (xthreads), output from the thread of the sending
process (uthread) or from netproc (replies, TCP). → The hooks may take
sleeping locks: PF_LOCK and the OpenBSD `rwlock`s on `mrlock`, the
OpenBSD `mutex`es on spin locks.

## Questions the prototype answers (once loaded)

lo0 seen or not, fragments on input/output, mbuf chain and contiguous
transport header, TCP/UDP checksums already done on output or delegated
(`M_CKSUMMED`), concurrent calls, drop by returning NULL (`drop-echo`
test).

## Build and load

    sh build.sh                      # MIPSpro, -64 -G 0, IP30 options
    ml ld -v -c pfproto.o -p pfproto # root; makes /hw/pfproto (0644)
    cat /hw/pfproto
    echo "drop-echo 1" > /hw/pfproto # root; drop test
    ml list                          # id of the module
    ml unld ID ; sleep 2 ; ml unld ID  # 1st: detaches (EBUSY), 2nd: unloads
