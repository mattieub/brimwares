/*
 * pf_irix.c: the PF module for IRIX 6.5 (IP30, 64-bit kernel).
 *
 * Driver prefix "pfdev" (pfopen, pfioctl... are PF's own names):
 *	ml ld -v -c pf.o -p pfdev
 * Device /hw/pf (character, 0600), ioctls with OpenBSD's encoding
 * (pf_ioccom.h), 64-bit callers only (struct layouts).
 *
 * Packets reach pf_test() through the three points prototype v4
 * measured (proto/NOTES.md), all in thread context at spl0:
 *  - ipf_process, IPv4 input (its output calls are ignored: if_output
 *    sees every outgoing packet, the IPv6 stack's IPv4 TCP included);
 *  - the AF_INET6 netproc input entry, in front of ip6_input;
 *  - ifp->if_output of every interface, IPv4 and IPv6 output.
 * NET_LOCK is taken shared around pf_test() and released before the
 * packet goes on, so that no hook runs inside another with it held.
 *
 * Unloading takes two "ml unld", PF stopped (pfctl -d): the first
 * detaches the hooks, the second (a second later, nothing in flight,
 * /hw/pf closed) stops the threads and timeouts and unloads.  Memory
 * still held by rules and states is reported, not freed.
 */
#include <sys/types.h>
#include <sys/param.h>
#include <sys/systm.h>
#include <sys/errno.h>
#include <sys/cmn_err.h>
#include <sys/cred.h>
#include <sys/conf.h>
#include <sys/ddi.h>
#include <sys/mload.h>
#include <sys/hwgraph.h>
#include <sys/kabi.h>
#include <sys/kthread.h>
#include <sys/mbuf.h>
#include <sys/socket.h>
#include <net/if.h>
#include <net/route.h>
#include <netinet/in.h>
#include <netinet/in_systm.h>
#include <netinet/ip.h>
#include <netinet/ip6.h>
#include <netinet/ipfilter.h>

#include <sys/mutex.h>
#include <sys/rwlock.h>
#include <sys/malloc.h>
#include <net/pfvar.h>
#include <pf_irix.h>

char	*pfdevmversion = M_VERSION;
int	 pfdevdevflag = D_MP;

/* kernel symbols no header declares (checked against /unix) */
extern struct ifnet	**ifindex2ifnet;
extern int		  if_index;
extern void		  network_input_setup(int, void (*)(struct mbuf *, void *));

void	pfattach(int);
int	pfopen(dev_t, int, int, struct proc *);
int	pfclose(dev_t, int, int, struct proc *);
int	pfioctl(dev_t, u_long, caddr_t, int, struct proc *);

#define PFDEV_NIF	64		/* = PF_IRIX_NIF */
#define PFDEV_IFHMAX	128		/* struct ifheader + link header */

typedef int (*pfdev_ifout_t)(struct ifnet *, struct mbuf *,
    struct sockaddr *, struct rtentry *);

static pfdev_ifout_t	 pfdev_orig[PFDEV_NIF];
static vertex_hdl_t	 pfdev_vhdl = GRAPH_VERTEX_NONE;
static volatile int	 pfdev_active;		/* hooks and ioctls in flight */
static volatile int	 pfdev_attached, pfdev_detaching, pfdev_isopen;
static int		 pfdev_in6_set;
static time_t		 pfdev_detached_at;

/* what the hooks could not give PF */
unsigned long	pf_irix_nextended, pf_irix_drop_private, pf_irix_drop_pullup,
		pf_irix_drop_prepend;

/* ====================================================================== */
/* packets */

static int
pfdev_extended(struct mbuf *m)
{
	for (; m != NULL; m = m->m_next)
		if (m->m_flags & M_EXTENDED)
			return (1);
	return (0);
}

/*
 * Packets PF found irregular ("short", "normalize", ...; not "match"):
 * with "pfctl -x notice", say where in PF, what PF did in the end (a
 * failed state lookup is followed by the rules) and show the packet, as
 * a DPFPRINTF would.  The first such reason of the packet is noted by
 * REASON_SET (transform.pl).  At most PFDEV_DIAG_MAX packets per load.
 */
int		 pf_irix_rs_code, pf_irix_rs_line;
const char	*pf_irix_rs_file;
static int	 pfdev_diag_left;
#define PFDEV_DIAG_MAX	64
#define PFDEV_DIAG_LINE	48		/* bytes per line of hex */
#define PFDEV_DIAG_LEN	(2 * PFDEV_DIAG_LINE)

static void
pfdev_diag(int af, int dir, struct ifnet *ifp, struct mbuf *m, int action)
{
	static const char *names[] = PFRES_NAMES;
	char hex[2 * PFDEV_DIAG_LEN + 1], lens[64];
	const char *file, *p;
	struct mbuf *n;
	int code, line, len, i, k, nm, l;
	u_char *cp;

	code = pf_irix_rs_code;
	line = pf_irix_rs_line;
	if (line == 0 || code < 0 || code >= PFRES_MAX)
		return;
	if (pf_status.debug < LOG_NOTICE || pfdev_diag_left <= 0)
		return;
	pfdev_diag_left--;
	file = pf_irix_rs_file != NULL ? pf_irix_rs_file : "?";
	for (p = file; *p != '\0'; p++)
		if (*p == '/')
			file = p + 1;
	len = k = nm = l = 0;
	lens[0] = '\0';
	for (n = m; n != NULL; n = n->m_next, nm++) {
		if (nm < 6 && l < (int)sizeof(lens) - 12) {
			char d[12];
			int v = n->m_len, j = 0;

			if (nm)
				lens[l++] = '+';
			if (v < 0)
				v = 0;
			do
				d[j++] = '0' + v % 10;
			while ((v /= 10) != 0);
			while (j > 0)
				lens[l++] = d[--j];
			lens[l] = '\0';
		}
		cp = mtod(n, u_char *);
		for (i = 0; i < n->m_len; i++, len++)
			if (k < 2 * PFDEV_DIAG_LEN) {
				hex[k++] = "0123456789abcdef"[cp[i] >> 4];
				hex[k++] = "0123456789abcdef"[cp[i] & 15];
			}
	}
	hex[k] = '\0';
	cmn_err(CE_NOTE, "pf: %s (%s) at %s:%d, %s %s%d %s, %d bytes (%s%s)",
	    action == PF_PASS ? "passed" : action == PF_DROP ? "drop" : "kept",
	    names[code], file, line, dir == PF_IN ? "in" : "out",
	    ifp->if_name, ifp->if_unit, af == AF_INET ? "inet" : "inet6",
	    len, m == NULL ? "freed by PF" : lens, nm > 6 ? "+..." : "");
	for (i = 0; i < k; i += 2 * PFDEV_DIAG_LINE) {
		char c = '\0';

		if (i + 2 * PFDEV_DIAG_LINE < k) {
			c = hex[i + 2 * PFDEV_DIAG_LINE];
			hex[i + 2 * PFDEV_DIAG_LINE] = '\0';
		}
		cmn_err(CE_NOTE, "pf:   %04d %s", i / 2, hex + i);
		if (c != '\0')
			hex[i + 2 * PFDEV_DIAG_LINE] = c;
	}
}
/*
 * Run pf_test() on *mp; NULL in *mp afterwards means dropped or kept by
 * PF (freed or queued).  The packet given back is what goes on.
 */
static int
pfdev_filter(int af, int dir, struct ifnet *ifp, struct mbuf **mp)
{
	struct pf_irix_pkthdr h;
	struct mbuf *m = *mp;
	struct ip *ip;
	int action, hlen;

	if (!pf_status.running)
		return (PF_PASS);
	if (pfdev_extended(m)) {
		/* PF could not handle it safely: not let through unseen */
		pf_irix_nextended++;
		m_freem(m);
		*mp = NULL;
		return (PF_DROP);
	}
	if ((m = pf_irix_m_head_private(m)) == NULL) {
		pf_irix_drop_private++;
		m_freem(*mp);
		*mp = NULL;
		return (PF_DROP);
	}
	hlen = af == AF_INET ? sizeof(struct ip) : sizeof(struct ip6_hdr);
	if (m->m_len < hlen && (m = m_pullup(m, hlen)) == NULL) {
		pf_irix_drop_pullup++;		/* m_pullup freed it */
		*mp = NULL;
		return (PF_DROP);
	}

	NET_LOCK_SHARED();
	(void)pf_irix_pkthdr_begin(m, dir == PF_IN ? PF_IRIX_IN : PF_IRIX_OUT,
	    ifp->if_index);
	pf_irix_rs_line = 0;
	action = pf_test(af, dir, ifp, &m);
	if (pf_irix_rs_line != 0)
		pfdev_diag(af, dir, ifp, m, action);
	if (m != NULL && dir == PF_OUT) {
		/* sums PF left to the "hardware" that will not come */
		if (pf_irix_pkthdr_take(m, &h) &&
		    (h.csum_flags & (M_TCP_CSUM_OUT | M_UDP_CSUM_OUT |
		    M_ICMP_CSUM_OUT)) && !(m->m_flags & M_CKSUMMED))
			pf_irix_out_cksum(m, af);
		/* IRIX computed ip_sum before if_output; NAT changed it */
		if (af == AF_INET) {
			ip = mtod(m, struct ip *);
			if (m->m_len >= (ip->ip_hl << 2)) {
				ip->ip_sum = 0;
				ip->ip_sum = in_cksum(m, ip->ip_hl << 2);
			}
		}
	}
	NET_UNLOCK_SHARED();
	pf_irix_pkthdr_release();

	if (m != NULL && action != PF_PASS) {
		m_freem(m);
		m = NULL;
	}
	*mp = m;
	return (action);
}

/* IPv4 input (ipf_process); output is filtered in if_output */
static struct mbuf *
pfdev_ipf(struct mbuf *m, int ifidx, int dir)
{
	struct ifnet *ifp;

	if (dir != IPF_IN || pfdev_detaching)
		return (m);
	atomicAddInt((int *)&pfdev_active, 1);
	ifp = (ifidx > 0 && ifidx <= if_index) ? ifindex2ifnet[ifidx] : NULL;
	if (ifp != NULL)
		(void)pfdev_filter(AF_INET, PF_IN, ifp, &m);
	atomicAddInt((int *)&pfdev_active, -1);
	return (m);			/* NULL: consumed, freed by PF */
}

/* IPv6 input: the packet comes with IRIX's struct ifheader in front */
static void
pfdev_in6(struct mbuf *m, void *arg)
{
	char save[PFDEV_IFHMAX];
	struct ifheader *ifh;
	struct ifnet *ifp;
	int hl;

	if (pfdev_detaching || !pf_status.running ||
	    m->m_len < (int)sizeof(struct ifheader))
		goto pass;
	ifh = mtod(m, struct ifheader *);
	hl = ifh->ifh_hdrlen;
	ifp = ifh->ifh_ifp;
	if (ifp == NULL || hl < (int)sizeof(struct ifheader) ||
	    hl > (int)sizeof(save) || hl > m->m_len)
		goto pass;
	atomicAddInt((int *)&pfdev_active, 1);
	bcopy(ifh, save, hl);
	m_adj(m, hl);
	(void)pfdev_filter(AF_INET6, PF_IN, ifp, &m);
	if (m != NULL) {
		M_PREPEND(m, hl, M_DONTWAIT);
		if (m == NULL)
			pf_irix_drop_prepend++;
		else
			bcopy(save, mtod(m, caddr_t), hl);
	}
	atomicAddInt((int *)&pfdev_active, -1);
	if (m == NULL)
		return;
pass:
	ip6_input(m, (struct route *)arg);
}

/* every interface's output */
static int
pfdev_output(struct ifnet *ifp, struct mbuf *m, struct sockaddr *dst,
    struct rtentry *rt)
{
	pfdev_ifout_t f;
	int idx = ifp->if_index, af, action;

	f = (idx > 0 && idx < PFDEV_NIF) ? pfdev_orig[idx] : NULL;
	if (f == NULL) {		/* cannot happen: not wrapped */
		m_freem(m);
		return (ENETDOWN);
	}
	if (pfdev_detaching || dst == NULL ||
	    (dst->sa_family != AF_INET && dst->sa_family != AF_INET6))
		return ((*f)(ifp, m, dst, rt));
	if (m->m_flags & PF_IRIX_M_GENERATED) {
		/* sent by PF (pftask): already filtered once */
		m->m_flags &= ~PF_IRIX_M_GENERATED;
		return ((*f)(ifp, m, dst, rt));
	}
	if (pf_irix_sender != NULL && pf_irix_sender == curthreadp)
		return ((*f)(ifp, m, dst, rt));	/* IRIX, on PF's behalf */

	/* the packet says what it is, whatever the route */
	af = dst->sa_family;
	if (m->m_len >= 1)
		af = (*mtod(m, u_char *) >> 4) == 6 ? AF_INET6 : AF_INET;
	atomicAddInt((int *)&pfdev_active, 1);
	action = pfdev_filter(af, PF_OUT, ifp, &m);
	atomicAddInt((int *)&pfdev_active, -1);
	if (m == NULL)
		return (action == PF_PASS ? 0 : EACCES);
	return ((*f)(ifp, m, dst, rt));
}

/* PF's own sends (pf_irix_net.c) skip the hook */
pfdev_ifout_t
pf_irix_orig_output(struct ifnet *ifp)
{
	int idx = ifp->if_index;

	if (idx > 0 && idx < PFDEV_NIF && pfdev_orig[idx] != NULL)
		return (pfdev_orig[idx]);
	return (ifp->if_output == pfdev_output ? NULL : ifp->if_output);
}

/* at attach and on every interface scan (new interfaces) */
void
pf_irix_wrap_outputs(void)
{
	struct ifnet *ifp;
	int i;

	if (!pfdev_attached || pfdev_detaching)
		return;
	for (i = 1; i < PFDEV_NIF && i <= if_index; i++) {
		ifp = ifindex2ifnet[i];
		if (ifp == NULL || ifp->if_output == NULL ||
		    ifp->if_output == pfdev_output)
			continue;
		pfdev_orig[i] = ifp->if_output;
		ifp->if_output = pfdev_output;
	}
}

static void
pfdev_unwrap_outputs(void)
{
	struct ifnet *ifp;
	int i;

	for (i = 1; i < PFDEV_NIF; i++) {
		ifp = i <= if_index ? ifindex2ifnet[i] : NULL;
		if (ifp != NULL && pfdev_orig[i] != NULL &&
		    ifp->if_output == pfdev_output)
			ifp->if_output = pfdev_orig[i];
	}
	/* pfdev_orig[] stays valid until the final unload */
}

/* ====================================================================== */
/* module */

int
pfdevinit(void)
{
	graph_error_t rc;
	int error;

	if (ipf_process != NULL) {
		cmn_err(CE_WARN, "pf: ipf_process already set (ipfilterd?), "
		    "not loading");
		return (EBUSY);
	}
	if ((error = pf_irix_kern_init()) != 0)
		return (error);
	pf_irix_mbuf_init();
	(void)pf_irix_net_init();
	pfattach(1);

	rc = hwgraph_char_device_add(GRAPH_VERTEX_NONE, "pf", "pfdev",
	    &pfdev_vhdl);
	if (rc != GRAPH_SUCCESS) {
		cmn_err(CE_WARN, "pf: hwgraph_char_device_add failed (%d)", rc);
		pfdev_vhdl = GRAPH_VERTEX_NONE;
	} else
		hwgraph_chmod(pfdev_vhdl, 0600);

	bzero(pfdev_orig, sizeof(pfdev_orig));
	pfdev_diag_left = PFDEV_DIAG_MAX;
	pfdev_detaching = 0;
	pfdev_attached = 1;
	(void)pf_irix_if_init();	/* interfaces, groups; wraps outputs */
	pf_irix_wrap_outputs();
	network_input_setup(AF_INET6, pfdev_in6);
	pfdev_in6_set = 1;
	ipf_process = pfdev_ipf;
	cmn_err(CE_NOTE, "pf: OpenBSD PF attached, disabled (pfctl -e); "
	    "/hw/pf");
	return (0);
}

int
pfdevunload(void)
{
	if (pfdev_attached) {
		if (pf_status.running) {
			cmn_err(CE_NOTE, "pf: still enabled, pfctl -d first");
			return (EBUSY);
		}
		ipf_process = NULL;
		if (pfdev_in6_set)
			network_input_setup(AF_INET6,
			    (void (*)(struct mbuf *, void *))ip6_input);
		pfdev_in6_set = 0;
		pfdev_detaching = 1;
		pfdev_unwrap_outputs();
		pfdev_attached = 0;
		pfdev_detached_at = lbolt;
		cmn_err(CE_NOTE, "pf: detached; unload again in a second");
		return (EBUSY);
	}
	if (pfdev_active != 0 || pfdev_isopen || lbolt - pfdev_detached_at < HZ)
		return (EBUSY);
	pf_irix_if_fini();
	if (pf_irix_kern_fini() != 0) {
		cmn_err(CE_WARN, "pf: pftask did not stop, not unloading");
		return (EBUSY);
	}
	pf_irix_net_fini();
	pf_irix_mbuf_fini();
	if (pfdev_vhdl != GRAPH_VERTEX_NONE) {
		hwgraph_edge_remove(hwgraph_root, "pf", NULL);
		hwgraph_vertex_destroy(pfdev_vhdl);
		pfdev_vhdl = GRAPH_VERTEX_NONE;
	}
	cmn_err(CE_NOTE, "pf: unloaded (states %u, extended mbufs %lu)",
	    (u_int)pf_status.states, pf_irix_nextended);
	return (0);
}

/* ====================================================================== */
/* /hw/pf: one minor; IRIX calls close on the last close only, so PF's
 * per-unit transactions are those of every open file together */

/* ARGSUSED */
int
pfdevopen(dev_t *devp, int oflag, int otyp, cred_t *crp)
{
	int error;

	if (pfdev_detaching)
		return (ENXIO);
	if ((error = pfopen((dev_t)0, oflag, otyp, NULL)) == 0)
		pfdev_isopen = 1;
	return (error);
}

/* ARGSUSED */
int
pfdevclose(dev_t dev, int oflag, int otyp, cred_t *crp)
{
	int error;

	error = pfclose((dev_t)0, oflag, otyp, NULL);
	pfdev_isopen = 0;
	return (error);
}

/* ARGSUSED */
int
pfdevioctl(dev_t dev, int cmd, void *arg, int mode, cred_t *crp, int *rvalp)
{
	u_long ucmd = (u_long)(u_int)cmd;
	size_t len = IOCPARM_LEN(ucmd);
	char stackbuf[128];
	caddr_t data = stackbuf;
	int error = 0;

	*rvalp = 0;
	if (pfdev_detaching)
		return (ENXIO);
	if (!ABI_IS_64BIT(get_current_abi()))
		return (EINVAL);	/* 32-bit layouts differ: pfctl -64 */
	if ((ucmd & IOC_DIRMASK) == 0)
		return (ENOTTY);
	if (len > sizeof(stackbuf))
		data = kmem_alloc(len, KM_SLEEP);
	if ((ucmd & IOC_IN) && len != 0) {
		if (copyin(arg, data, len) != 0)
			error = EFAULT;
	} else if ((ucmd & IOC_OUT) && len != 0)
		bzero(data, len);
	else if (ucmd & IOC_VOID)
		*(caddr_t *)data = arg;

	if (error == 0) {
		atomicAddInt((int *)&pfdev_active, 1);
		error = pfioctl((dev_t)0, ucmd, data, mode, NULL);
		atomicAddInt((int *)&pfdev_active, -1);
	}
	if (error == 0 && (ucmd & IOC_OUT) && len != 0 &&
	    copyout(data, arg, len) != 0)
		error = EFAULT;
	if (data != stackbuf)
		kmem_free(data, len);
	return (error);
}
