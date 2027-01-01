/*
 * pfproto - prototype for a PF port to IRIX 6.5 (IP30, 64-bit kernel).
 *
 * Loadable character driver that installs itself on the kernel hook
 *	struct mbuf *(*ipf_process)(struct mbuf *, int if_index, int dir)
 * (netinet/ipfilter.h), called by ip_input() after the header checksum
 * check and by ip_output() right before if_output (once per fragment).
 * A NULL return means "packet consumed": the hook must m_freem() it.
 *
 * It only observes, to answer the questions a PF port depends on:
 * directions and interfaces seen (lo0 ?), fragments, mbuf layout
 * (is the transport header contiguous ?), transport checksums on output
 * (already computed, or offloaded with M_CKSUMMED ?), reentrancy.
 * One optional test: dropping incoming ICMP echo requests, to check
 * that a NULL return is handled (enabled by writing "drop-echo 1").
 *
 * Statistics are read from /hw/pfproto (text).  Unloading takes two
 * "ml unld": the first detaches the hook and returns EBUSY, the second
 * (at least one second later, with no call in flight) unloads.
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
#include <sys/socket.h>
#include <net/if.h>
#include <netinet/in.h>
#include <netinet/in_systm.h>
#include <netinet/ip.h>
#include <netinet/ip_icmp.h>
#include <netinet/tcp.h>
#include <netinet/udp.h>
#include <netinet/ipfilter.h>

char *pfprotomversion = M_VERSION;
int pfprotodevflag = D_MP;

extern struct ifnet **ifindex2ifnet;	/* bsd.a, not in the headers */
extern int if_index;			/* highest interface index */
/* lbolt: sys/systm.h (time_t is 32 bits in the IRIX 64-bit ABI too) */
typedef char pfp_lbolt_is_32[(sizeof(lbolt) == 4) ? 1 : -1];

#define NIF	16			/* interface indexes tracked */
#define NCK	256			/* packets whose checksum is verified */

struct pfp_stats {
	long	calls[2];		/* by direction */
	long	bytes[2];
	long	byif[2][NIF];
	long	badif[2];		/* index out of range */
	long	proto[2][4];		/* tcp, udp, icmp, other */
	long	frag[2];		/* MF or offset set */
	long	chain[2];		/* more than one mbuf */
	long	split[2];		/* transport header not in 1st mbuf */
	long	cluster[2];		/* first mbuf is a cluster */
	long	cksummed[2];		/* M_CKSUMMED on first mbuf */
	long	ck_ok[2], ck_bad[2], ck_zero[2], ck_done[2];
	long	lenmis[2];		/* ip_len != chain length */
	long	dropped;		/* echo requests dropped by test */
	int	maxactive;
	int	minlen[2], maxlen[2];
};

/* ip_input/ip_output read ifp->if_index at offset 24 (disassembly). */
typedef char pfp_ifindex_at_24[(offsetof(struct ifnet, if_index) == 24) ? 1 : -1];

static struct pfp_stats st;
static volatile int active;		/* calls in flight */
static int attached;
static int detaching;
static time_t detached_at;
static int drop_echo;
static vertex_hdl_t pfp_vhdl = GRAPH_VERTEX_NONE;
static char namebuf[NIF][IFNAMSIZ];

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
			if (*odd)
				sum += *p++;
			else
				sum += (u_int)*p++ << 8;
			*odd = !*odd;
		}
	}
	return sum;
}

static int
pfp_cksum_ok(struct mbuf *m, struct ip *ip, int hlen, int plen)
{
	u_int sum = 0;
	int odd = 0;

	sum += (ntohl(ip->ip_src.s_addr) >> 16) + (ntohl(ip->ip_src.s_addr) & 0xffff);
	sum += (ntohl(ip->ip_dst.s_addr) >> 16) + (ntohl(ip->ip_dst.s_addr) & 0xffff);
	sum += ip->ip_p;
	sum += plen;
	sum = pfp_sum(m, hlen, plen, sum, &odd);
	while (sum >> 16)
		sum = (sum & 0xffff) + (sum >> 16);
	return sum == 0xffff;
}

static void
pfp_minmax(int d, int len)
{
	if (st.minlen[d] == 0 || len < st.minlen[d])
		st.minlen[d] = len;
	if (len > st.maxlen[d])
		st.maxlen[d] = len;
}

static struct mbuf *
pfp_hook(struct mbuf *m, int ifidx, int dir)
{
	struct ip *ip;
	struct mbuf *n;
	int d = (dir == IPF_OUT), hlen, iplen, chainlen, a, thlen;

	a = atomicAddInt(&active, 1);
	if (a > st.maxactive)
		st.maxactive = a;
	if (detaching)
		goto out;

	atomicAddLong(&st.calls[d], 1);
	if (ifidx > 0 && ifidx < NIF)
		atomicAddLong(&st.byif[d][ifidx], 1);
	else
		atomicAddLong(&st.badif[d], 1);

	chainlen = 0;
	for (n = m; n != NULL; n = n->m_next)
		chainlen += n->m_len;
	if (m->m_next != NULL)
		atomicAddLong(&st.chain[d], 1);
	if (M_HASCL(m))
		atomicAddLong(&st.cluster[d], 1);
	if (m->m_flags & M_CKSUMMED)
		atomicAddLong(&st.cksummed[d], 1);

	if (m->m_len < sizeof(struct ip))
		goto out;		/* ip_input guarantees it; count below */
	ip = mtod(m, struct ip *);
	hlen = ip->ip_hl << 2;
	iplen = ntohs(ip->ip_len);
	atomicAddLong(&st.bytes[d], iplen);
	pfp_minmax(d, iplen);
	if (iplen != chainlen)
		atomicAddLong(&st.lenmis[d], 1);
	if (ntohs(ip->ip_off) & (IP_MF | IP_OFFMASK))
		atomicAddLong(&st.frag[d], 1);

	switch (ip->ip_p) {
	case IPPROTO_TCP:  atomicAddLong(&st.proto[d][0], 1); thlen = sizeof(struct tcphdr); break;
	case IPPROTO_UDP:  atomicAddLong(&st.proto[d][1], 1); thlen = sizeof(struct udphdr); break;
	case IPPROTO_ICMP: atomicAddLong(&st.proto[d][2], 1); thlen = ICMP_MINLEN; break;
	default:           atomicAddLong(&st.proto[d][3], 1); thlen = 0; break;
	}
	if (thlen && m->m_len < hlen + thlen &&
	    (ntohs(ip->ip_off) & IP_OFFMASK) == 0)
		atomicAddLong(&st.split[d], 1);

	/* Transport checksum of the first NCK whole TCP/UDP packets. */
	if ((ip->ip_p == IPPROTO_TCP || ip->ip_p == IPPROTO_UDP) &&
	    (ntohs(ip->ip_off) & (IP_MF | IP_OFFMASK)) == 0 &&
	    iplen == chainlen && st.ck_done[d] < NCK) {
		atomicAddLong(&st.ck_done[d], 1);
		if (ip->ip_p == IPPROTO_UDP && m->m_len >= hlen + 8 &&
		    ((struct udphdr *)((char *)ip + hlen))->uh_sum == 0)
			atomicAddLong(&st.ck_zero[d], 1);
		else if (pfp_cksum_ok(m, ip, hlen, iplen - hlen))
			atomicAddLong(&st.ck_ok[d], 1);
		else
			atomicAddLong(&st.ck_bad[d], 1);
	}

	/* Optional test: drop incoming echo requests (needs m_freem). */
	if (drop_echo && d == 0 && ip->ip_p == IPPROTO_ICMP &&
	    (ntohs(ip->ip_off) & IP_OFFMASK) == 0 && m->m_len >= hlen + ICMP_MINLEN &&
	    ((struct icmp *)((char *)ip + hlen))->icmp_type == ICMP_ECHO) {
		atomicAddLong(&st.dropped, 1);
		atomicAddInt(&active, -1);
		m_freem(m);
		return NULL;
	}
out:
	atomicAddInt(&active, -1);
	return m;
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
	bzero(&st, sizeof st);
	detaching = 0;
	ipf_process = pfp_hook;
	attached = 1;
	cmn_err(CE_NOTE, "pfproto: attached to ipf_process (struct ifnet if_index at %d)",
	    (int)(__psint_t)&((struct ifnet *)0)->if_index);
	return 0;
}

int
pfprotounload(void)
{
	if (attached) {
		ipf_process = NULL;
		detaching = 1;
		attached = 0;
		detached_at = lbolt;
		cmn_err(CE_NOTE, "pfproto: hook detached; unload again in a second "
		    "(in=%ld out=%ld)", st.calls[0], st.calls[1]);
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

static char rbuf[4096];

static int
pfp_format(void)
{
	char *p = rbuf, *e = rbuf + sizeof rbuf;
	int d, i;
	static const char *dn[2] = { "in", "out" };

#define P(args) do { if (p < e - 200) { sprintf args; p += strlen(p); } } while (0)
	P((p, "pfproto attached=%d detaching=%d drop-echo=%d maxactive=%d if_index=%d\n",
	    attached, detaching, drop_echo, st.maxactive, if_index));
	for (d = 0; d < 2; d++) {
		P((p, "%s: calls=%ld bytes=%ld len=%d..%d tcp=%ld udp=%ld icmp=%ld other=%ld\n",
		    dn[d], st.calls[d], st.bytes[d], st.minlen[d], st.maxlen[d],
		    st.proto[d][0], st.proto[d][1], st.proto[d][2], st.proto[d][3]));
		P((p, "%s: frag=%ld chain=%ld split=%ld cluster=%ld cksummed=%ld lenmis=%ld badif=%ld\n",
		    dn[d], st.frag[d], st.chain[d], st.split[d], st.cluster[d],
		    st.cksummed[d], st.lenmis[d], st.badif[d]));
		P((p, "%s: l4cksum checked=%ld ok=%ld bad=%ld udpzero=%ld\n",
		    dn[d], st.ck_done[d], st.ck_ok[d], st.ck_bad[d], st.ck_zero[d]));
	}
	for (i = 1; i < NIF && i <= if_index; i++) {
		struct ifnet *ifp = ifindex2ifnet ? ifindex2ifnet[i] : NULL;

		namebuf[i][0] = '\0';
		if (ifp != NULL && ifp->if_name != NULL)
			sprintf(namebuf[i], "%.8s%d", ifp->if_name, ifp->if_unit);
		P((p, "if %d %s: in=%ld out=%ld\n", i, namebuf[i],
		    st.byif[0][i], st.byif[1][i]));
	}
	P((p, "dropped-echo=%ld\n", st.dropped));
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
	if (strncmp(cmd, "drop-echo 1", 11) == 0)
		drop_echo = 1;
	else if (strncmp(cmd, "drop-echo 0", 11) == 0)
		drop_echo = 0;
	else
		return EINVAL;
	return 0;
}
