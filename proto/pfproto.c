/*
 * pfproto - prototype for a PF port to IRIX 6.5 (IP30, 64-bit kernel).
 *
 * Loadable character driver that observes every IP packet through three
 * interception points, without changing anything:
 *
 *  1. ipf_process (netinet/ipfilter.h), the kernel's own hook:
 *	struct mbuf *(*ipf_process)(struct mbuf *, int if_index, int dir)
 *     ip_input() calls it for every IPv4 packet (after the header checks);
 *     ip_output() too, but TCP and UDP do not go through ip_output() on
 *     this INET6 kernel (tcp_output -> tcp6_output -> ip6_output unless
 *     INP_COMPATV4), so on output it only sees ICMP, raw and forwarded
 *     packets.  A NULL return means "consumed": the hook must m_freem().
 *  2. The AF_INET6 entry of the netproc input table, replaced through
 *     network_input_setup(AF_INET6, ...): ip6_input(m, arg) gets the
 *     packet with its struct ifheader (ifp, hdrlen, af) in front.
 *  3. ifp->if_output of every interface, wrapped: all IPv4 and IPv6
 *     output, whichever stack built it, goes through it.
 *
 * Statistics are read from /hw/pfproto (text).  One optional test drops
 * incoming ICMP echo requests at point 1 ("drop-echo 1", root).
 * Unloading takes two "ml unld": the first detaches everything and
 * returns EBUSY, the second (a second later, no call in flight) unloads.
 */

#include <sys/types.h>
#include <stddef.h>
#include <sys/param.h>
#include <sys/systm.h>
#include <sys/errno.h>
#include <sys/cmn_err.h>
#include <sys/cred.h>
#include <sys/uio.h>
#include <sys/conf.h>
#include <sys/ddi.h>
#include <sys/mload.h>
#include <sys/hwgraph.h>
#include <sys/atomic_ops.h>
#include <sys/mbuf.h>
#include <sys/pda.h>
#include <sys/kthread.h>
#include <sys/socket.h>
#include <net/if.h>
#include <net/route.h>
#include <netinet/in.h>
#include <netinet/in_systm.h>
#include <netinet/ip.h>
#include <netinet/ip6.h>
#include <netinet/ip_icmp.h>
#include <netinet/tcp.h>
#include <netinet/udp.h>
#include <netinet/ipfilter.h>

char *pfprotomversion = M_VERSION;
int pfprotodevflag = D_MP;

/* Kernel symbols that no header declares (checked against /unix). */
extern struct ifnet **ifindex2ifnet;
extern int if_index;
extern void network_input_setup(int, void (*)(struct mbuf *, void *));
extern void ip6_input(struct mbuf *, void *);

typedef int (*ifout_t)(struct ifnet *, struct mbuf *, struct sockaddr *,
    struct rtentry *);

/* Offsets the kernel code uses (read in the disassembly of bsd.a). */
typedef char pfp_ifindex_at_24[(offsetof(struct ifnet, if_index) == 24) ? 1 : -1];
typedef char pfp_ifoutput_at_104[(offsetof(struct ifnet, if_output) == 104) ? 1 : -1];
typedef char pfp_ifh_af_at_10[(offsetof(struct ifheader, ifh_af) == 10) ? 1 : -1];
typedef char pfp_lbolt_is_32[(sizeof(lbolt) == 4) ? 1 : -1];

#define NIF	16			/* interface indexes handled */
#define NCK	256			/* packets whose checksum is verified */

enum { P_HOOK, P_IN6, P_OUT, NPT };	/* interception points */
static const char *ptname[NPT] = { "ipf_process", "in6-table", "if_output" };

struct pfp_pt {				/* one point, one address family */
	long	calls, bytes;
	long	tcp, udp, icmp, other;
	long	frag, chain, split, cluster, cksummed, lenmis, notip;
	long	ck_done, ck_ok, ck_bad, ck_pseudo, ck_zero, iphdr_bad;
	long	byif[NIF];
	int	minlen, maxlen;
};

/* [point][0 = IPv4 in, 1 = IPv4 out, 2 = IPv6 in, 3 = IPv6 out] */
static struct pfp_pt st[NPT][4];
static long dropped, badif, nonip_out;
static int maxactive;
static volatile int active;		/* calls in flight */
static int attached, detaching;
static time_t detached_at;
static int drop_echo, drop_echo_out;
static long dropped_out;

/*
 * Samples of IPv4 TCP/UDP packets at if_output, to understand what the
 * checksum field holds when M_CKSUMMED is set (hardware or lo0 finish).
 * data = folded sum of the transport segment with the field counted as 0;
 * pseudo = folded pseudo-header sum (addresses, protocol, length).
 */
#define NSMP 8
struct pfp_smp {
	u_short	field, data, pseudo, iplen;
	u_char	proto, mflags;
	short	ifidx;
	u_short	sport, dport;
};
static struct pfp_smp smp[NSMP];
static int nsmp;
static vertex_hdl_t pfp_vhdl = GRAPH_VERTEX_NONE;
static ifout_t orig_output[NIF];	/* by if_index; NULL: not wrapped */
static int in6_wrapped;

/* One's complement sum over len bytes of a chain, from offset off. */
static u_int
pfp_sum(struct mbuf *m, int off, int len, u_int sum, int *odd)
{
	for (; m != NULL && len > 0; m = m->m_next) {
		u_char *p;
		int n;

		if (off >= m->m_len) {
			off -= m->m_len;
			continue;
		}
		p = mtod(m, u_char *) + off;
		n = m->m_len - off;
		off = 0;
		if (n > len)
			n = len;
		len -= n;
		while (n-- > 0) {
			sum += *odd ? *p : (u_int)*p << 8;
			p++;
			*odd = !*odd;
		}
	}
	return sum;
}

static u_int
pfp_fold(u_int sum)
{
	while (sum >> 16)
		sum = (sum & 0xffff) + (sum >> 16);
	return sum;
}

static u_int
pfp_words(const void *v, int len)
{
	const u_short *w = v;
	u_int sum = 0;

	for (; len > 1; len -= 2)
		sum += ntohs(*w++);
	return sum;
}

/*
 * Check the TCP/UDP checksum of a packet whose transport header starts
 * at off; pseudo is the pseudo-header sum without the length.  Counts
 * "pseudo" when the field only holds the pseudo-header sum (offload).
 */
static void
pfp_l4check(struct pfp_pt *s, struct mbuf *m, int off, int plen, u_int pseudo,
    int proto, u_short field)
{
	u_int sum;
	int odd = 0;

	atomicAddLong(&s->ck_done, 1);
	if (proto == IPPROTO_UDP && field == 0) {
		atomicAddLong(&s->ck_zero, 1);
		return;
	}
	pseudo += proto + plen;
	sum = pfp_fold(pfp_sum(m, off, plen, pseudo, &odd));
	if (sum == 0xffff)
		atomicAddLong(&s->ck_ok, 1);
	else if (ntohs(field) == pfp_fold(pseudo) ||
	    ntohs(field) == (~pfp_fold(pseudo) & 0xffff))
		atomicAddLong(&s->ck_pseudo, 1);
	else
		atomicAddLong(&s->ck_bad, 1);
}

static void
pfp_minmax(struct pfp_pt *s, int len)
{
	if (s->minlen == 0 || len < s->minlen)
		s->minlen = len;
	if (len > s->maxlen)
		s->maxlen = len;
}

/*
 * Look at the IP packet starting at offset off of chain m.  pt is the
 * interception point, out the direction.  Returns the address family
 * index used, or -1 if this is not IP.
 */
static int
pfp_look(int pt, int out, struct mbuf *m, int off, int ifidx)
{
	struct pfp_pt *s;
	struct mbuf *n;
	u_char *p;
	int chainlen = 0, v, avail;

	for (n = m; n != NULL; n = n->m_next)
		chainlen += n->m_len;
	chainlen -= off;
	avail = m->m_len - off;
	if (avail < 1)
		return -1;
	p = mtod(m, u_char *) + off;
	v = *p >> 4;
	if (v == 4 && avail >= sizeof(struct ip))
		s = &st[pt][out];
	else if (v == 6 && avail >= sizeof(struct ip6_hdr))
		s = &st[pt][2 + out];
	else
		return -1;

	atomicAddLong(&s->calls, 1);
	if (ifidx > 0 && ifidx < NIF)
		atomicAddLong(&s->byif[ifidx], 1);
	else
		atomicAddLong(&badif, 1);
	if (m->m_next != NULL)
		atomicAddLong(&s->chain, 1);
	if (M_HASCL(m))
		atomicAddLong(&s->cluster, 1);
	if (m->m_flags & M_CKSUMMED)
		atomicAddLong(&s->cksummed, 1);

	if (v == 4) {
		struct ip *ip = (struct ip *)p;
		int hlen = ip->ip_hl << 2, iplen = ntohs(ip->ip_len);
		int offf = ntohs(ip->ip_off), thlen = 0;
		u_short field = 0;

		atomicAddLong(&s->bytes, iplen);
		pfp_minmax(s, iplen);
		if (iplen != chainlen)
			atomicAddLong(&s->lenmis, 1);
		if (avail >= hlen && pfp_fold(pfp_words(ip, hlen)) != 0xffff)
			atomicAddLong(&s->iphdr_bad, 1);
		if (offf & (IP_MF | IP_OFFMASK))
			atomicAddLong(&s->frag, 1);
		switch (ip->ip_p) {
		case IPPROTO_TCP:  atomicAddLong(&s->tcp, 1); thlen = sizeof(struct tcphdr); break;
		case IPPROTO_UDP:  atomicAddLong(&s->udp, 1); thlen = sizeof(struct udphdr); break;
		case IPPROTO_ICMP: atomicAddLong(&s->icmp, 1); thlen = ICMP_MINLEN; break;
		default:           atomicAddLong(&s->other, 1); break;
		}
		if (thlen && (offf & IP_OFFMASK) == 0 && avail < hlen + thlen)
			atomicAddLong(&s->split, 1);
		if ((ip->ip_p == IPPROTO_TCP || ip->ip_p == IPPROTO_UDP) &&
		    (offf & (IP_MF | IP_OFFMASK)) == 0 && iplen == chainlen &&
		    avail >= hlen + thlen && s->ck_done < NCK) {
			field = ip->ip_p == IPPROTO_TCP ?
			    ((struct tcphdr *)(p + hlen))->th_sum :
			    ((struct udphdr *)(p + hlen))->uh_sum;
			pfp_l4check(s, m, off + hlen, iplen - hlen,
			    pfp_words(&ip->ip_src, 8), ip->ip_p, field);
			if (pt == P_OUT && nsmp < NSMP) {
				int i = atomicAddInt(&nsmp, 1) - 1, odd = 0;
				u_int d;

				if (i < NSMP) {
					d = pfp_fold(pfp_sum(m, off + hlen,
					    iplen - hlen, 0, &odd));
					/* remove the field from the sum */
					d = pfp_fold(d + (~ntohs(field) & 0xffff));
					smp[i].field = ntohs(field);
					smp[i].data = (u_short)d;
					smp[i].pseudo = (u_short)pfp_fold(
					    pfp_words(&ip->ip_src, 8) + ip->ip_p +
					    iplen - hlen);
					smp[i].iplen = (u_short)iplen;
					smp[i].proto = ip->ip_p;
					smp[i].mflags = m->m_flags;
					smp[i].ifidx = (short)ifidx;
					smp[i].sport = ntohs(*(u_short *)(p + hlen));
					smp[i].dport = ntohs(*(u_short *)(p + hlen + 2));
				}
			}
		}
	} else {
		struct ip6_hdr *ip6 = (struct ip6_hdr *)p;
		int plen = ntohs(ip6->ip6_plen), nxt = ip6->ip6_nxt;
		int hlen = sizeof(struct ip6_hdr), thlen = 0;
		u_short field = 0;

		atomicAddLong(&s->bytes, plen + hlen);
		pfp_minmax(s, plen + hlen);
		if (plen + hlen != chainlen)
			atomicAddLong(&s->lenmis, 1);
		switch (nxt) {
		case IPPROTO_TCP:    atomicAddLong(&s->tcp, 1); thlen = sizeof(struct tcphdr); break;
		case IPPROTO_UDP:    atomicAddLong(&s->udp, 1); thlen = sizeof(struct udphdr); break;
		case 58:             atomicAddLong(&s->icmp, 1); break;	/* ICMPv6 */
		case 44:             atomicAddLong(&s->frag, 1);	/* fragment */
		default:             atomicAddLong(&s->other, 1); break;
		}
		if (thlen && avail < hlen + thlen)
			atomicAddLong(&s->split, 1);
		if (thlen && plen + hlen == chainlen && avail >= hlen + thlen &&
		    s->ck_done < NCK) {
			field = nxt == IPPROTO_TCP ?
			    ((struct tcphdr *)(p + hlen))->th_sum :
			    ((struct udphdr *)(p + hlen))->uh_sum;
			pfp_l4check(s, m, off + hlen, plen,
			    pfp_words(&ip6->ip6_src, 32), nxt, field);
		}
	}
	return v == 4 ? out : 2 + out;
}

/*
 * Calling context of each point, to choose PF's locks: thread type
 * (0 none, 1 KT_XTHREAD interrupt thread, 2 KT_STHREAD system thread,
 * 3 KT_UTHREAD process in a system call), whether the status register
 * is at spl0 (sema.h: spinlock_islocked() is !isspl0(getsr())), and the
 * kernel stack in use (pda.h PDA_CUR*STK, 0..4).
 */
static long ctx_type[NPT][4][2];	/* [point][k_type][at spl0] */
static long ctx_stack[NPT][5];

static void
pfp_ctx(int pt)
{
	kthread_t *kt = curthreadp;
	int ty = kt == NULL ? 0 : kt->k_type, s0 = isspl0((uint)getsr()) ? 1 : 0;
	int ks = private.p_kstackflag;

	if (ty < 0 || ty > 3)
		ty = 0;
	atomicAddLong(&ctx_type[pt][ty][s0], 1);
	if (ks >= 0 && ks < 5)
		atomicAddLong(&ctx_stack[pt][ks], 1);
}

static void
pfp_enter(void)
{
	int a = atomicAddInt(&active, 1);

	if (a > maxactive)
		maxactive = a;
}

/* Point 1: the kernel hook (IPv4 input, part of IPv4 output). */
static struct mbuf *
pfp_hook(struct mbuf *m, int ifidx, int dir)
{
	struct ip *ip;
	int hlen;

	pfp_enter();
	if (detaching)
		goto out;
	pfp_ctx(P_HOOK);
	pfp_look(P_HOOK, dir == IPF_OUT, m, 0, ifidx);

	/* Optional test: drop incoming echo requests (needs m_freem). */
	ip = mtod(m, struct ip *);
	hlen = ip->ip_hl << 2;
	if (drop_echo && dir == IPF_IN && ip->ip_p == IPPROTO_ICMP &&
	    (ntohs(ip->ip_off) & IP_OFFMASK) == 0 &&
	    m->m_len >= hlen + ICMP_MINLEN &&
	    ((struct icmp *)((char *)ip + hlen))->icmp_type == ICMP_ECHO) {
		atomicAddLong(&dropped, 1);
		atomicAddInt(&active, -1);
		m_freem(m);
		return NULL;
	}
out:
	atomicAddInt(&active, -1);
	return m;
}

/* Point 2: IPv6 input, in front of ip6_input. */
static void
pfp_in6(struct mbuf *m, void *arg)
{
	pfp_enter();
	if (!detaching)
		pfp_ctx(P_IN6);
	if (!detaching && m->m_len >= sizeof(struct ifheader)) {
		struct ifheader *ifh = mtod(m, struct ifheader *);
		int idx = ifh->ifh_ifp != NULL ? ifh->ifh_ifp->if_index : 0;

		pfp_look(P_IN6, 0, m, ifh->ifh_hdrlen, idx);
	}
	atomicAddInt(&active, -1);
	ip6_input(m, arg);
}

/* Point 3: every interface's output routine. */
static int
pfp_output(struct ifnet *ifp, struct mbuf *m, struct sockaddr *dst,
    struct rtentry *rt)
{
	ifout_t f;
	int idx = ifp->if_index;

	pfp_enter();
	f = (idx > 0 && idx < NIF) ? orig_output[idx] : NULL;
	if (!detaching && f != NULL) {
		pfp_ctx(P_OUT);
		if (dst != NULL && (dst->sa_family == AF_INET ||
		    dst->sa_family == AF_INET6))
			pfp_look(P_OUT, 1, m, 0, idx);
		else
			atomicAddLong(&nonip_out, 1);

		/* Optional test: drop outgoing IPv4 echo requests. */
		if (drop_echo_out && m->m_len >= sizeof(struct ip)) {
			struct ip *ip = mtod(m, struct ip *);
			int hlen = ip->ip_hl << 2;

			if (ip->ip_v == 4 && ip->ip_p == IPPROTO_ICMP &&
			    (ntohs(ip->ip_off) & IP_OFFMASK) == 0 &&
			    m->m_len >= hlen + ICMP_MINLEN &&
			    ((struct icmp *)((char *)ip + hlen))->icmp_type == ICMP_ECHO) {
				atomicAddLong(&dropped_out, 1);
				atomicAddInt(&active, -1);
				m_freem(m);
				return EACCES;
			}
		}
	}
	atomicAddInt(&active, -1);
	if (f == NULL) {		/* cannot happen: not wrapped */
		m_freem(m);
		return ENETDOWN;
	}
	return (*f)(ifp, m, dst, rt);
}

static void
pfp_wrap_outputs(void)
{
	int i;

	for (i = 1; i < NIF && i <= if_index; i++) {
		struct ifnet *ifp = ifindex2ifnet[i];

		if (ifp == NULL || ifp->if_output == NULL ||
		    ifp->if_output == pfp_output)
			continue;
		orig_output[i] = ifp->if_output;
		ifp->if_output = pfp_output;
	}
}

static void
pfp_unwrap_outputs(void)
{
	int i;

	for (i = 1; i < NIF; i++) {
		struct ifnet *ifp = i <= if_index ? ifindex2ifnet[i] : NULL;

		if (ifp != NULL && orig_output[i] != NULL &&
		    ifp->if_output == pfp_output)
			ifp->if_output = orig_output[i];
	}
	/* orig_output[] stays valid until the final unload. */
}

int
pfprotoinit(void)
{
	graph_error_t rc;

	if (ipf_process != NULL) {
		cmn_err(CE_WARN, "pfproto: ipf_process already set (ipfilterd?), not attaching");
		return EBUSY;
	}
	rc = hwgraph_char_device_add(GRAPH_VERTEX_NONE, "pfproto", "pfproto", &pfp_vhdl);
	if (rc != GRAPH_SUCCESS) {
		cmn_err(CE_WARN, "pfproto: hwgraph_char_device_add failed (%d)", rc);
		pfp_vhdl = GRAPH_VERTEX_NONE;
	} else
		hwgraph_chmod(pfp_vhdl, 0644);
	bzero(st, sizeof st);
	bzero(orig_output, sizeof orig_output);
	detaching = 0;
	pfp_wrap_outputs();
	network_input_setup(AF_INET6, pfp_in6);
	in6_wrapped = 1;
	ipf_process = pfp_hook;
	attached = 1;
	cmn_err(CE_NOTE, "pfproto: attached (ipf_process, AF_INET6 input, if_output)");
	return 0;
}

int
pfprotounload(void)
{
	if (attached) {
		ipf_process = NULL;
		if (in6_wrapped)
			network_input_setup(AF_INET6, ip6_input);
		in6_wrapped = 0;
		pfp_unwrap_outputs();
		detaching = 1;
		attached = 0;
		detached_at = lbolt;
		cmn_err(CE_NOTE, "pfproto: detached; unload again in a second");
		return EBUSY;
	}
	if (active != 0 || lbolt - detached_at < HZ)
		return EBUSY;
	if (pfp_vhdl != GRAPH_VERTEX_NONE) {
		hwgraph_edge_remove(hwgraph_root, "pfproto", NULL);
		hwgraph_vertex_destroy(pfp_vhdl);
		pfp_vhdl = GRAPH_VERTEX_NONE;
	}
	cmn_err(CE_NOTE, "pfproto: unloaded");
	return 0;
}

/* ARGSUSED */
int
pfprotoopen(dev_t *devp, int flag, int otyp, cred_t *crp)
{
	return 0;
}

/* ARGSUSED */
int
pfprotoclose(dev_t dev, int flag, int otyp, cred_t *crp)
{
	return 0;
}

static char rbuf[8192];

/* The kernel sprintf has no precision: copy at most n characters. */
static void
pfp_strn(char *d, const char *s, int n)
{
	while (n-- > 0 && *s != '\0')
		*d++ = *s++;
	*d = '\0';
}

static int
pfp_format(void)
{
	char *p = rbuf, *e = rbuf + sizeof rbuf;
	static const char *fam[4] = { "v4 in ", "v4 out", "v6 in ", "v6 out" };
	int pt, f, i;

#define P(args) do { if (p < e - 256) { sprintf args; p += strlen(p); } } while (0)
	/* All arguments are long: the kernel sprintf misreads an int that
	 * is passed on the stack (after the 8th argument). */
	P((p, "pfproto attached=%ld detaching=%ld drop-echo=%ld drop-echo-out=%ld "
	    "maxactive=%ld if_index=%ld in6=%ld badif=%ld nonip_out=%ld "
	    "dropped-echo=%ld dropped-echo-out=%ld\n",
	    (long)attached, (long)detaching, (long)drop_echo, (long)drop_echo_out,
	    (long)maxactive, (long)if_index, (long)in6_wrapped, badif, nonip_out,
	    dropped, dropped_out));
	for (pt = 0; pt < NPT; pt++) {
		long *t = &ctx_type[pt][0][0], *k = ctx_stack[pt];

		P((p, "ctx %s: none=%ld/%ld xthread=%ld/%ld sthread=%ld/%ld "
		    "uthread=%ld/%ld (spl0/raised)", ptname[pt], t[1], t[0],
		    t[3], t[2], t[5], t[4], t[7], t[6]));
		P((p, " stack usr=%ld ker=%ld int=%ld idl=%ld uli=%ld\n",
		    k[0], k[1], k[2], k[3], k[4]));
	}
	for (i = 0; i < NSMP && i < nsmp; i++)
		P((p, "sample %ld: if=%ld proto=%ld len=%ld ports=%ld>%ld mflags=0x%lx "
		    "field=0x%lx data=0x%lx pseudo=0x%lx\n", (long)i,
		    (long)smp[i].ifidx, (long)smp[i].proto, (long)smp[i].iplen,
		    (long)smp[i].sport, (long)smp[i].dport, (long)smp[i].mflags,
		    (long)smp[i].field, (long)smp[i].data, (long)smp[i].pseudo));
	for (pt = 0; pt < NPT; pt++)
		for (f = 0; f < 4; f++) {
			struct pfp_pt *s = &st[pt][f];

			if (s->calls == 0)
				continue;
			P((p, "%s %s calls=%ld bytes=%ld len=%d..%d tcp=%ld udp=%ld "
			    "icmp=%ld other=%ld frag=%ld\n", ptname[pt], fam[f],
			    s->calls, s->bytes, s->minlen, s->maxlen, s->tcp, s->udp,
			    s->icmp, s->other, s->frag));
			P((p, "%s %s chain=%ld split=%ld cluster=%ld cksummed=%ld "
			    "lenmis=%ld iphdr_bad=%ld l4ck: n=%ld ok=%ld bad=%ld "
			    "pseudo=%ld udp0=%ld\n", ptname[pt], fam[f], s->chain,
			    s->split, s->cluster, s->cksummed, s->lenmis, s->iphdr_bad,
			    s->ck_done, s->ck_ok, s->ck_bad, s->ck_pseudo, s->ck_zero));
			P((p, "%s %s by if:", ptname[pt], fam[f]));
			for (i = 1; i < NIF; i++)
				if (s->byif[i])
					P((p, " %d=%ld", i, s->byif[i]));
			P((p, "\n"));
		}
	for (i = 1; i < NIF && i <= if_index; i++) {
		struct ifnet *ifp = ifindex2ifnet[i];
		char name[12];

		name[0] = '\0';
		if (ifp != NULL && ifp->if_name != NULL)
			pfp_strn(name, ifp->if_name, 8);
		P((p, "if %d = %s%d flags=0x%x wrapped=%d\n", i, name,
		    ifp != NULL ? ifp->if_unit : -1, ifp != NULL ? ifp->if_flags : 0,
		    ifp != NULL && ifp->if_output == pfp_output));
	}
#undef P
	return (int)(p - rbuf);
}

/* ARGSUSED */
int
pfprotoread(dev_t dev, uio_t *uiop, cred_t *crp)
{
	int len = pfp_format();

	if (uiop->uio_offset >= len)
		return 0;
	return uiomove(rbuf + uiop->uio_offset, len - uiop->uio_offset, UIO_READ, uiop);
}

/* Commands: "drop-echo 0" / "drop-echo 1" (root only). */
/* ARGSUSED */
int
pfprotowrite(dev_t dev, uio_t *uiop, cred_t *crp)
{
	char cmd[32];
	int n = (int)uiop->uio_resid, err;

	if (!_CAP_CRABLE(crp, CAP_NETWORK_MGT))
		return EPERM;
	if (n <= 0 || n >= sizeof cmd)
		return EINVAL;
	if ((err = uiomove(cmd, n, UIO_WRITE, uiop)) != 0)
		return err;
	cmd[n] = '\0';
	if (strncmp(cmd, "drop-echo-out 1", 15) == 0)
		drop_echo_out = 1;
	else if (strncmp(cmd, "drop-echo-out 0", 15) == 0)
		drop_echo_out = 0;
	else if (strncmp(cmd, "drop-echo 1", 11) == 0)
		drop_echo = 1;
	else if (strncmp(cmd, "drop-echo 0", 11) == 0)
		drop_echo = 0;
	else if (strncmp(cmd, "samples", 7) == 0)
		nsmp = 0;		/* take a new series */
	else
		return EINVAL;
	return 0;
}
