/*
 * pf_irix_net.c: OpenBSD network stack services for PF on IRIX.
 *
 * Emission: PF sends packets (TCP RST, syncookies, ICMP errors, af-to,
 * route-to) from inside pf_test(), with its locks held and the hooks'
 * NET_LOCK shared.  On IRIX ip_output()/icmp_error() send at once, into
 * if_output, which is the PF hook again: everything PF sends is queued
 * here and sent by the pftask thread, as OpenBSD queues ip_send() for
 * softnet.  Packets PF generated carry PF_IRIX_M_GENERATED so that the
 * output hook lets them through once.
 *
 * Not on IRIX yet (counted, packet dropped): IPv6 emission (the 7th
 * argument of IRIX ip6_output is not known), af-to, fragmentation for
 * route-to, "delay".  Socket lookups (user/group rules) find nothing.
 */
#include <sys/types.h>
#include <sys/param.h>
#include <sys/systm.h>
#include <sys/errno.h>
#include <sys/mbuf.h>
#include <sys/socket.h>
#include <sys/sema.h>
#include <sys/kthread.h>
#include <net/if.h>
#include <net/route.h>
#include <netinet/in.h>
#include <netinet/in_systm.h>
#include <netinet/ip.h>
#include <netinet/ip_var.h>
#include <netinet/ip_icmp.h>
#include <netinet/tcp.h>
#include <netinet/udp.h>
#include <netinet/ip6.h>

#include <sys/mutex.h>
#include <sys/malloc.h>
#include <pf_irix_net.h>
#include <pf_irix.h>

/* ====================================================================== */
/* variables OpenBSD's stack exports */

int	pf_irix_ip_defttl = 64;		/* IPDEFTTL */
int	pf_irix_ip_mtudisc = 1;
int	pf_irix_max_linkhdr = 16;	/* Ethernet, aligned */
int	pf_irix_ip6_forwarding = 0;
int	pf_irix_multipath = 0;
int	pf_irix_securelevel = 0;
int	pf_irix_ip_directedbcast = 0;
long	pf_irix_nmbclust = NMBCLUSTERS;
const struct in6_addr pf_in6mask128 = { { { 0xffffffff, 0xffffffff,
    0xffffffff, 0xffffffff } } };

struct inpcbtable { int ipt_dummy; };
struct inpcbtable pf_irix_tcbtable, pf_irix_udbtable;

/* what could not be done, for /hw/pf */
unsigned long	pf_irix_drop_v6send, pf_irix_drop_afto, pf_irix_drop_frag,
		pf_irix_drop_delay, pf_irix_drop_sendq, pf_irix_sent;

/* ====================================================================== */
/* the send queue */

enum pf_irix_sq_kind { SQ_IP, SQ_ICMP, SQ_IFOUT, SQ_IP6, SQ_ICMP6 };

struct pf_irix_sq {
	struct pf_irix_sq	*sq_next;
	int			 sq_kind;
	struct mbuf		*sq_m;
	struct ifnet		*sq_ifp;		/* SQ_IFOUT */
	union {
		struct sockaddr		sa;
		struct sockaddr_in	sin;
		struct sockaddr_in6	sin6;
	}			 sq_dst;
	int			 sq_type, sq_code, sq_mtu;
	int			 sq_param;		/* SQ_ICMP6 */
	u_int			 sq_ifidx;		/* SQ_ICMP, SQ_ICMP6 */
	u_int32_t		 sq_dest;
};

#define PF_IRIX_SQ_MAX	256

static lock_t			pf_sq_lock;
static struct pf_irix_sq	*pf_sq_head, **pf_sq_tail = &pf_sq_head;
static int			pf_sq_len;

static void pf_irix_sendq_drain(void);

/* queue: the item is freed and its mbuf too on failure */
static void
pf_irix_sq_put(struct pf_irix_sq *sq)
{
	int s;

	s = mutex_spinlock(&pf_sq_lock);
	if (pf_sq_len >= PF_IRIX_SQ_MAX || pf_irix_sendq_run == NULL) {
		mutex_spinunlock(&pf_sq_lock, s);
		pf_irix_drop_sendq++;
		m_freem(sq->sq_m);
		pf_free(sq, M_PF, sizeof(*sq));
		return;
	}
	sq->sq_next = NULL;
	*pf_sq_tail = sq;
	pf_sq_tail = &sq->sq_next;
	pf_sq_len++;
	pf_irix_sendq_pending = 1;
	mutex_spinunlock(&pf_sq_lock, s);
	pf_irix_tq_wakeup();
}

static struct pf_irix_sq *
pf_irix_sq_new(int kind, struct mbuf *m)
{
	struct pf_irix_sq *sq;

	sq = pf_malloc(sizeof(*sq), M_PF, M_NOWAIT | M_ZERO);
	if (sq == NULL) {
		pf_irix_drop_sendq++;
		(void)pf_irix_pkthdr_take(m, NULL);
		m_freem(m);
		return (NULL);
	}
	sq->sq_kind = kind;
	sq->sq_m = m;
	return (sq);
}

/*
 * A packet leaves PF: forget its side header, keep what matters in the
 * mbuf itself (generated mark), finish the checksums PF left to the
 * "hardware" if the packet will not get them from IRIX.
 */
static void
pf_irix_leave_pf(struct mbuf *m, int af)
{
	struct pf_irix_pkthdr h;

	if (!pf_irix_pkthdr_take(m, &h))
		bzero(&h, sizeof(h));
	if (h.pf.flags & PF_TAG_GENERATED)
		m->m_flags |= PF_IRIX_M_GENERATED;
	if ((h.csum_flags & (M_TCP_CSUM_OUT | M_UDP_CSUM_OUT |
	    M_ICMP_CSUM_OUT)) && !(m->m_flags & M_CKSUMMED))
		pf_irix_out_cksum(m, af);
}

/* ====================================================================== */
/* what PF calls (pf_irix_net.h): the real IRIX functions are used above,
 * below this point the names are PF's */

/* ip_send(): TCP RST, syncookie replies */
void
pf_irix_ip_send(struct mbuf *m)
{
	struct pf_irix_sq *sq;

	pf_irix_leave_pf(m, AF_INET);
	if ((sq = pf_irix_sq_new(SQ_IP, m)) != NULL)
		pf_irix_sq_put(sq);
}

void
pf_irix_ip6_send(struct mbuf *m)
{
	struct pf_irix_sq *sq;

	pf_irix_leave_pf(m, AF_INET6);
	if ((sq = pf_irix_sq_new(SQ_IP6, m)) != NULL)
		pf_irix_sq_put(sq);
}

/* icmp_error() with OpenBSD's arguments: m is the offending packet */
void
pf_irix_icmp_error(struct mbuf *m, int type, int code, u_int32_t dest,
    int mtu)
{
	struct pf_irix_sq *sq;
	struct pf_irix_pkthdr h;

	if (!pf_irix_pkthdr_take(m, &h))
		bzero(&h, sizeof(h));
	if ((sq = pf_irix_sq_new(SQ_ICMP, m)) == NULL)
		return;
	sq->sq_type = type;
	sq->sq_code = code;
	sq->sq_dest = dest;
	sq->sq_mtu = mtu;
	/*
	 * IRIX icmp_error() takes the interface the packet came in by (its 4th
	 * argument) and reads it: in_broadcast(ip_dst, ifp) for any unicast
	 * destination. NULL was a panic (TLB miss in in_broadcast, 1/1/2027).
	 */
	sq->sq_ifidx = h.ph_ifidx;
	/* the error IRIX builds is generated by PF: let it out */
	pf_irix_sq_put(sq);
}

/* icmp6_error(): m is the offending packet, as for IPv4 */
void
pf_irix_icmp6_error(struct mbuf *m, int type, int code, int param)
{
	struct pf_irix_sq *sq;
	struct pf_irix_pkthdr h;

	if (!pf_irix_pkthdr_take(m, &h))
		bzero(&h, sizeof(h));
	if ((sq = pf_irix_sq_new(SQ_ICMP6, m)) == NULL)
		return;
	sq->sq_type = type;
	sq->sq_code = code;
	sq->sq_param = param;
	sq->sq_ifidx = h.ph_ifidx;	/* IRIX picks the source from it */
	pf_irix_sq_put(sq);
}

/* af-to */
void
pf_irix_ip_forward(struct mbuf *m, struct ifnet *ifp, struct route *ro,
    int flags)
{
	(void)pf_irix_pkthdr_take(m, NULL);
	pf_irix_drop_afto++;
	m_freem(m);
}

int
pf_irix_ip_output(struct mbuf *m, int flags)
{
	struct pf_irix_sq *sq;

	pf_irix_leave_pf(m, AF_INET);
	if ((sq = pf_irix_sq_new(SQ_IP, m)) != NULL)
		pf_irix_sq_put(sq);
	return (0);
}

void
pf_irix_ip6_forward(struct mbuf *m, struct route *ro, int flags)
{
	(void)pf_irix_pkthdr_take(m, NULL);
	pf_irix_drop_afto++;
	m_freem(m);
}

int
pf_irix_ip6_output(struct mbuf *m, int flags)
{
	(void)pf_irix_pkthdr_take(m, NULL);
	pf_irix_drop_v6send++;
	m_freem(m);
	return (0);
}

/* route-to, reply-to: through the interface's own if_output */
int
pf_irix_if_output_tso(struct ifnet *ifp, struct mbuf **mp,
    struct sockaddr *dst, struct rtentry *rt, u_int mtu)
{
	struct pf_irix_sq *sq;
	struct mbuf *m = *mp;
	int af = dst->sa_family;

	if (m_length(m) > (int)mtu)
		return (0);		/* PF fragments it (not on IRIX) */
	*mp = NULL;
	pf_irix_leave_pf(m, af);
	if (af == AF_INET6) {
		pf_irix_drop_v6send++;
		m_freem(m);
		return (0);
	}
	if ((sq = pf_irix_sq_new(SQ_IFOUT, m)) == NULL)
		return (ENOBUFS);
	sq->sq_ifp = ifp;
	bcopy(dst, &sq->sq_dst, af == AF_INET6 ? sizeof(sq->sq_dst.sin6) :
	    sizeof(sq->sq_dst.sin));
	pf_irix_sq_put(sq);
	return (0);
}

int
pf_irix_if_output_ml(struct ifnet *ifp, struct mbuf_list *ml,
    struct sockaddr *dst, struct rtentry *rt)
{
	pf_irix_drop_frag += ml_purge(ml);
	return (EMSGSIZE);
}

int
pf_irix_if_enqueue(struct ifnet *ifp, struct mbuf *m)
{
	(void)pf_irix_pkthdr_take(m, NULL);
	pf_irix_drop_delay++;
	m_freem(m);
	return (ENOBUFS);
}

int
pf_irix_ip_fragment(struct mbuf *m, struct mbuf_list *ml, struct ifnet *ifp,
    u_long mtu)
{
	(void)pf_irix_pkthdr_take(m, NULL);
	pf_irix_drop_frag++;
	m_freem(m);
	return (EMSGSIZE);
}

int
pf_irix_ip6_fragment(struct mbuf *m, struct mbuf_list *ml, int hlen,
    u_char nextproto, u_long mtu)
{
	(void)pf_irix_pkthdr_take(m, NULL);
	pf_irix_drop_frag++;
	m_freem(m);
	return (EMSGSIZE);
}

/* IPv6 reassembly: remove the fragment header at offset (netinet6/frag6.c) */
int
pf_irix_frag6_deletefraghdr(struct mbuf *m, int offset)
{
	struct mbuf *t;

	if (m->m_len >= offset + (int)sizeof(struct ip6_frag)) {
		/* the head is private: the hooks make it so */
		ovbcopy(mtod(m, caddr_t), mtod(m, caddr_t) +
		    sizeof(struct ip6_frag), offset);	/* overlapping */
		m->m_off += sizeof(struct ip6_frag);
		m->m_len -= sizeof(struct ip6_frag);
	} else {
		if ((t = pf_m_split(m, offset, M_NOWAIT)) == NULL)
			return (ENOMEM);
		m_adj(t, sizeof(struct ip6_frag));
		m_cat(m, t);
	}
	return (0);
}

/* ====================================================================== */
/* checksums */

/* finish TCP/UDP/ICMP sums in software (no M_CKSUMMED on the packet) */
void
pf_irix_out_cksum(struct mbuf *m, int af)
{
	struct ip *ip;
	struct ip6_hdr *ip6;
	int hlen, len, proto, off;
	u_int16_t sum;

	if (af == AF_INET) {
		if (m->m_len < (int)sizeof(struct ip))
			return;
		ip = mtod(m, struct ip *);
		hlen = ip->ip_hl << 2;
		len = ntohs(ip->ip_len) - hlen;
		proto = ip->ip_p;
		if (ip->ip_off & htons(IP_MF | IP_OFFMASK))
			return;		/* a fragment: nothing to do here */
	} else {
		if (m->m_len < (int)sizeof(struct ip6_hdr))
			return;
		ip6 = mtod(m, struct ip6_hdr *);
		hlen = sizeof(struct ip6_hdr);	/* PF's own packets */
		len = ntohs(ip6->ip6_plen);
		proto = ip6->ip6_nxt;
	}
	switch (proto) {
	case IPPROTO_TCP:
		off = hlen + offsetof(struct tcphdr, th_sum);
		break;
	case IPPROTO_UDP:
		off = hlen + offsetof(struct udphdr, uh_sum);
		break;
	case IPPROTO_ICMP:
		off = hlen + 2;
		break;
	case IPPROTO_ICMPV6:
		off = hlen + 2;
		break;
	default:
		return;
	}
	if (m_length(m) < off + 2)
		return;
	sum = 0;
	pf_m_copyback(m, off, 2, &sum, M_NOWAIT);
	if (proto == IPPROTO_ICMP)
		sum = in4_cksum(m, 0, hlen, len);
	else if (af == AF_INET)
		sum = in4_cksum(m, (u_int8_t)proto, hlen, len);
	else
		sum = in6_cksum(m, (u_int8_t)proto, hlen, len);
	if (proto == IPPROTO_UDP && sum == 0)
		sum = 0xffff;
	pf_m_copyback(m, off, 2, &sum, M_NOWAIT);
}

void
pf_irix_in_hdr_cksum_out(struct mbuf *m, struct ifnet *ifp)
{
	struct ip *ip = mtod(m, struct ip *);

	ip->ip_sum = 0;
	ip->ip_sum = in_cksum(m, ip->ip_hl << 2);
}

void
pf_irix_in_proto_cksum_out(struct mbuf *m, struct ifnet *ifp)
{
	if (!(m->m_flags & M_CKSUMMED))
		pf_irix_out_cksum(m, AF_INET);
}

void
pf_irix_in6_proto_cksum_out(struct mbuf *m, struct ifnet *ifp)
{
	if (!(m->m_flags & M_CKSUMMED))
		pf_irix_out_cksum(m, AF_INET6);
}

int
pf_irix_in_mask2len(struct in_addr *mask)
{
	u_int32_t m = ntohl(mask->s_addr);
	int n = 0;

	while (n < 32 && (m & 0x80000000U)) {
		m <<= 1;
		n++;
	}
	return (n);
}

int
pf_irix_in6_mask2len(struct in6_addr *mask, u_char *lim0)
{
	u_char *p = (u_char *)mask, *lim = lim0 != NULL ? lim0 : p + 16;
	int x = 0, y;

	for (; p < lim && *p == 0xff; p++)
		x += 8;
	if (p < lim)
		for (y = 0; y < 8 && (*p & (0x80 >> y)); y++)
			x++;
	return (x);
}

/* ====================================================================== */
/* routes, sockets, misc */

struct rtentry *
pf_irix_rtalloc(struct sockaddr *sa, int flags, unsigned int tableid)
{
	struct rtentry *rt;

	ROUTE_RDLOCK();
	rt = rtalloc1(sa, flags != 0);
	ROUTE_UNLOCK();
	return (rt);
}

struct inpcb *
pf_irix_in_pcblookup(struct inpcbtable *t, int af, const void *faddr,
    u_int16_t fport, const void *laddr, u_int16_t lport, int listen)
{
	return (NULL);		/* user/group rules: not yet on IRIX */
}

struct inpcb *
pf_irix_in_pcbref(struct inpcb *inp)
{
	return (inp);
}

void
pf_irix_in_pcbunref(struct inpcb *inp)
{
}

uid_t
pf_irix_so_euid(struct socket *so)
{
	return ((uid_t)-1);
}

gid_t
pf_irix_so_egid(struct socket *so)
{
	return ((gid_t)-1);
}

pid_t
pf_irix_so_cpid(struct socket *so)
{
	return (NO_PID);
}

u_int16_t
pf_irix_ip_randomid(void)
{
	u_int16_t id;

	do
		id = (u_int16_t)arc4random();
	while (id == 0);
	return (id);
}

#undef inet_ntop
const char *
pf_inet_ntop(int af, const void *src, char *dst, size_t size)
{
	char tmp[64];

	tmp[0] = '\0';
	(void)inet_ntop(af, (unsigned char *)src, tmp);
	tmp[sizeof(tmp) - 1] = '\0';
	strlcpy(dst, tmp, size);
	return (dst);
}

void
pf_irix_divert_packet(struct mbuf *m, int dir, u_int16_t port)
{
	(void)pf_irix_pkthdr_take(m, NULL);
	m_freem(m);
}

/* ====================================================================== */
/*
 * The real IRIX functions from here on (pf_irix_net.h gave PF their
 * OpenBSD signatures).  Whatever IRIX sends while pftask is inside one
 * of these calls comes from PF (the ICMP error icmp_error() builds, for
 * instance): the output hook lets it through (pf_irix_sender).
 */
#undef ip_output
#undef icmp_error
#undef ip6_output
#undef icmp6_error

/*
 * IRIX 6.5.30 (netinet/ip6_var.h, netinet/ip6_icmp.h; not included here,
 * their names clash with PF's).  The last argument of ip6_output() is
 * the offset of the checksum in the transport header, for ip6_output()
 * to compute it (TCP 16, UDP 6, ICMPv6 2 in IRIX's own callers, from
 * ipv6.a); negative: none.  PF's packets carry their sums already.
 */
struct ip6_pktopts;
struct ip6_moptions;
struct inpcb;
extern int	ip6_output(struct mbuf *, struct ip6_pktopts *, struct route *,
		    int, struct ip6_moptions *, struct inpcb *, int);
extern void	icmp6_error(struct mbuf *, int, int, caddr_t, struct ifnet *);
extern struct ifnet *pf_irix_if_get(unsigned int);	/* net/if_var.h */

void *volatile	pf_irix_sender;

/* run by pftask */
static void
pf_irix_sendq_drain(void)
{
	struct pf_irix_sq *sq;
	struct mbuf *m;
	struct ifnet *ifp;
	int (*out)(struct ifnet *, struct mbuf *, struct sockaddr *,
	    struct rtentry *);
	int s;

	for (;;) {
		s = mutex_spinlock(&pf_sq_lock);
		if ((sq = pf_sq_head) != NULL) {
			if ((pf_sq_head = sq->sq_next) == NULL)
				pf_sq_tail = &pf_sq_head;
			pf_sq_len--;
		}
		mutex_spinunlock(&pf_sq_lock, s);
		if (sq == NULL)
			break;
		m = sq->sq_m;
		pf_irix_sender = curthreadp;
		switch (sq->sq_kind) {
		case SQ_IP:
			(void)ip_output(m, NULL, NULL, 0, NULL, NULL);
			pf_irix_sent++;
			break;
		case SQ_ICMP:
			/*
			 * IRIX icmp_error(m, type, code, ifp, dest, destifp,
			 * ipsec): ifp, the interface of m, must be valid (see
			 * pf_irix_icmp_error); destifp may be NULL (no MTU in a
			 * "need frag" then: IRIX checks it).
			 */
			ifp = pf_irix_if_get(sq->sq_ifidx);
			if (ifp == NULL) {
				m_freem(m);
				pf_irix_drop_sendq++;
				break;
			}
			(void)icmp_error(m, sq->sq_type, sq->sq_code, ifp,
			    *(struct in_addr *)&sq->sq_dest, (struct ifnet *)NULL,
			    (struct ipsec *)NULL);
			pf_irix_sent++;
			break;
		case SQ_IP6:
			(void)ip6_output(m, NULL, NULL, 0, NULL, NULL, -1);
			pf_irix_sent++;
			break;
		case SQ_ICMP6:
			/* a NULL ifp is checked by icmp6_reflect() */
			icmp6_error(m, sq->sq_type, sq->sq_code,
			    (caddr_t)(__psint_t)sq->sq_param,
			    pf_irix_if_get(sq->sq_ifidx));
			pf_irix_sent++;
			break;
		case SQ_IFOUT:
			out = pf_irix_orig_output(sq->sq_ifp);
			if (out != NULL) {
				(void)(*out)(sq->sq_ifp, m, &sq->sq_dst.sa, NULL);
				pf_irix_sent++;
			} else
				m_freem(m);
			break;
		default:
			m_freem(m);
		}
		pf_irix_sender = NULL;
		pf_free(sq, M_PF, sizeof(*sq));
	}
}

/* ====================================================================== */

int
pf_irix_net_init(void)
{
	spinlock_init(&pf_sq_lock, "pfsendq");
	pf_sq_head = NULL;
	pf_sq_tail = &pf_sq_head;
	pf_sq_len = 0;
	pf_irix_sendq_run = pf_irix_sendq_drain;
	return (0);
}

/* unload, pftask stopped: drop what is left */
void
pf_irix_net_fini(void)
{
	struct pf_irix_sq *sq;

	pf_irix_sendq_run = NULL;
	while ((sq = pf_sq_head) != NULL) {
		pf_sq_head = sq->sq_next;
		m_freem(sq->sq_m);
		pf_free(sq, M_PF, sizeof(*sq));
	}
	pf_sq_tail = &pf_sq_head;
	pf_sq_len = 0;
	spinlock_destroy(&pf_sq_lock);
}
