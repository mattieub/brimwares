/*
 * pf_irix_net.h: the OpenBSD network stack interfaces PF uses, on IRIX.
 *
 * transform.pl makes net/pfvar.h include this file first, so every PF file
 * sees it.  It includes the IRIX headers PF relies on before anything
 * else, so that the wrappers below (icmp_error, rtalloc, inet_ntop...)
 * are defined after the IRIX prototypes they replace.
 * Functions are implemented in pf_irix_net.c.
 */
#ifndef _PF_IRIX_NET_H_
#define _PF_IRIX_NET_H_

#include <sys/param.h>
#include <sys/systm.h>
#include <sys/errno.h>
#include <sys/file.h>		/* FREAD, FWRITE */
#include <sys/endian.h>	/* htons... : identities, big-endian */
#include <sys/mbuf.h>
#include <sys/socket.h>
#include <sys/malloc.h>		/* shadow: pf_malloc */
#include <net/if.h>
#include <net/route.h>
#include <netinet/in.h>
#include <netinet/in_systm.h>
#include <netinet/ip.h>
#include <netinet/ip_icmp.h>
#include <netinet/tcp.h>
#include <netinet/udp.h>
#include <netinet/ip6.h>
#include <netinet/icmp6.h>
#include <netinet/in_var.h>
#include <netinet/ip_var.h>
#include <netinet/ip6_var.h>
#include <netinet/in_pcb.h>

/* ---- limits ---------------------------------------------------------- */
#ifndef UINT8_MAX
#define UINT8_MAX	0xffU
#endif
#ifndef UINT16_MAX
#define UINT16_MAX	0xffffU
#endif
#ifndef UINT32_MAX
#define UINT32_MAX	0xffffffffU
#endif
#ifndef UINT_MAX
#define UINT_MAX	0xffffffffU
#endif
#ifndef INT_MAX
#define INT_MAX		0x7fffffff
#endif
#ifndef offsetof
#define offsetof(t, m)	((size_t)&((t *)0)->m)
#endif
#define NMBCLUSTERS	4096	/* sizes PF's fragment pools only */

/* ---- sockaddrs --------------------------------------------------------- */
/*
 * IRIX sockaddrs have no length byte (BSD 4.3 layout, 16-bit family).
 * PF's tables key their radix trees on a length byte: they use the
 * *_new layouts IRIX declares for its own routing sockets.  Addresses
 * PF hands to IRIX are plain IRIX sockaddrs (transform.pl drops the
 * "->sin_len = " assignments there).
 */
union sockaddr_union {
	struct sockaddr_new	sa;
	struct sockaddr_in_new	sin;
	struct sockaddr_in6_new	sin6;
};

extern const struct in6_addr pf_in6mask128;
#define in6mask128		pf_in6mask128
#define __IPV6_ADDR_INT32_ONE	1U		/* htonl(1), big-endian */
#define __IPV6_ADDR_INT32_MLL	0xff020000U

/* ---- TCP, ICMP: OpenBSD values missing from IRIX ------------------------ */
#ifndef TH_ECE
#define TH_ECE			0x40
#endif
#ifndef TH_CWR
#define TH_CWR			0x80
#endif
#ifndef TCPOLEN_MAXSEG
#define TCPOLEN_MAXSEG		4
#endif
#define TCPOPT_SACK_PERMITTED	4
#define TCPOLEN_SACK_PERMITTED	2
#ifndef TCPOPT_SACK
#define TCPOPT_SACK		5
#endif
#define TCPOLEN_SACK		8
#define MAX_TCPOPTLEN		40
struct sackblk {
	tcp_seq	start;
	tcp_seq	end;
};
extern int tcp_mssdflt;			/* IRIX kernel */

#ifndef IPTOS_ECN_MASK
#define IPTOS_ECN_MASK		0x03
#endif
#ifndef ICMP_UNREACH_FILTER_PROHIB
#define ICMP_UNREACH_FILTER_PROHIB	13
#endif
#ifndef ICMP_UNREACH_HOST_PRECEDENCE
#define ICMP_UNREACH_HOST_PRECEDENCE	14
#endif
#ifndef ICMP_UNREACH_PRECEDENCE_CUTOFF
#define ICMP_UNREACH_PRECEDENCE_CUTOFF	15
#endif
#ifndef ICMP_PARAMPROB_ERRATPTR
#define ICMP_PARAMPROB_ERRATPTR		0
#endif
#ifndef ICMP_PARAMPROB_LENGTH
#define ICMP_PARAMPROB_LENGTH		2
#endif
#define ICMP_IPV6_WHEREAREYOU		33
#define ICMP_IPV6_IAMHERE		34
#define ICMP_MOBILE_REGREQUEST		35
#define ICMP_MOBILE_REGREPLY		36
#ifndef MLD_LISTENER_QUERY
#define MLD_LISTENER_QUERY		130
#define MLD_LISTENER_REPORT		131
#define MLD_LISTENER_DONE		132
#endif
#ifndef ICMP6_WRUREQUEST
#define ICMP6_WRUREQUEST		139
#define ICMP6_WRUREPLY			140
#endif
#ifndef MLD_MTRACE
#define MLD_MTRACE_RESP			200
#define MLD_MTRACE			201
#endif
#ifndef ICMP6_DST_UNREACH_BEYONDSCOPE
#define ICMP6_DST_UNREACH_BEYONDSCOPE	2
#endif
#ifndef IFT_ENC
#define IFT_ENC				0xf4	/* never matches on IRIX */
#endif

/* ---- stack variables OpenBSD exports ---------------------------------- */
extern int pf_irix_ip_defttl, pf_irix_ip_mtudisc, pf_irix_max_linkhdr;
extern int pf_irix_ip6_forwarding, pf_irix_multipath, pf_irix_securelevel;
#define ip_defttl		pf_irix_ip_defttl
#define ip_mtudisc		pf_irix_ip_mtudisc
#define max_linkhdr		pf_irix_max_linkhdr
#define ip6_forwarding		pf_irix_ip6_forwarding
#define ipmultipath		pf_irix_multipath
#define ip6_multipath		pf_irix_multipath
#define securelevel		pf_irix_securelevel
#define IPV6_FORWARDING		0x1
#define IPV6_FORWARDING_IPSEC	0x2
#define ip6stat_inc(c)		((void)0)
#define ipstat_inc(c)		((void)0)
#define tcpstat_inc(c)		((void)0)

/* ---- routing --------------------------------------------------------- */
struct rtentry	*pf_irix_rtalloc(struct sockaddr *, int, unsigned int);
#define rtalloc(sa, fl, tid)	pf_irix_rtalloc((sa), (fl), (tid))
#define PF_RT_IFIDX(rt)		((rt)->rt_ifp != NULL ? (rt)->rt_ifp->if_index : 0)
#define sintosa(s)		((struct sockaddr *)(s))
#define RT_RESOLVE		1
#define RT_TABLEID_MAX		0	/* no routing domains on IRIX */
#define PF_RT_LABELID(rt)	0	/* no route labels on IRIX */
#define rtalloc_mpath(sa, src, tid)	pf_irix_rtalloc((sa), 0, (tid))
#define rtable_iterate(rt)	(rtfree(rt), (struct rtentry *)NULL)
/* interface addresses: IRIX ifnets have no list, the layer walks them */
struct ifaddr	*pf_irix_if_addr_next(struct ifnet *, struct ifaddr *);
#define PF_IF_ADDR_FOREACH(ifa, ifp) \
	for ((ifa) = pf_irix_if_addr_next((ifp), NULL); (ifa) != NULL; \
	    (ifa) = pf_irix_if_addr_next((ifp), (ifa)))
#define sstosa(s)		((struct sockaddr *)(s))
#ifndef satosin
#define satosin(s)		((struct sockaddr_in *)(s))
#endif
/* satosin6, sin6tosa: IRIX netinet/in6_var.h */

/* ---- forwarding and output (af-to, route-to): OpenBSD signatures ----- */
extern int ipforwarding;			/* IRIX kernel */
extern int pf_irix_ip_directedbcast;
#define ip_forwarding		ipforwarding
#define ip_directedbcast	pf_irix_ip_directedbcast
#define IP_REDIRECT		0x10000	/* private to the wrappers */
#define IP_FORWARDING_IPSEC	0x20000
#define IPV6_REDIRECT		0x10000
#define IPV6_HLIMDEC		1
void	pf_irix_ip_forward(struct mbuf *, struct ifnet *, struct route *, int);
int	pf_irix_ip_output(struct mbuf *, int);
void	pf_irix_ip6_forward(struct mbuf *, struct route *, int);
int	pf_irix_ip6_output(struct mbuf *, int);
#define ip_forward(m, ifp, ro, fl)	pf_irix_ip_forward((m), (ifp), (ro), (fl))
#define ip_output(m, o, ro, fl, imo, inp, ipsec) pf_irix_ip_output((m), (fl))
#define ip6_forward(m, ro, fl)		pf_irix_ip6_forward((m), (ro), (fl))
#define ip6_output(m, o, ro, fl, imo, inp) pf_irix_ip6_output((m), (fl))
/* IRIX: ia_ifa is not the first member of struct in_ifaddr */
#define ifatoia(ifa)		((struct in_ifaddr *)((char *)(ifa) - \
				    offsetof(struct in_ifaddr, ia_ifa)))
#ifndef IPOPT_RA
#define IPOPT_RA		148
#endif
#ifndef MLDV2_LISTENER_REPORT
#define MLDV2_LISTENER_REPORT	143
#endif
#define PACKET_TAG_PF_DIVERT	0x0200
#define IFQ_MAXPRIO		7
extern long pf_irix_nmbclust;		/* = NMBCLUSTERS */
#define nmbclust		pf_irix_nmbclust

/* ---- ICMP errors: OpenBSD signatures ------------------------------------ */
void	pf_irix_icmp_error(struct mbuf *, int, int, u_int32_t, int);
void	pf_irix_icmp6_error(struct mbuf *, int, int, int);
#define icmp_error(m, t, c, dst, mtu)	pf_irix_icmp_error((m), (t), (c), (dst), (mtu))
#define icmp6_error(m, t, c, p)		pf_irix_icmp6_error((m), (t), (c), (p))

/* ---- inet_ntop: the IRIX kernel's has 3 arguments ----------------------- */
const char *pf_inet_ntop(int, const void *, char *, size_t);
#define inet_ntop(af, s, d, l)	pf_inet_ntop((af), (s), (d), (l))

/* ---- protocol control blocks ------------------------------------------- */
struct inpcbtable;
extern struct inpcbtable pf_irix_tcbtable, pf_irix_udbtable;
#define tcbtable		pf_irix_tcbtable
#define udbtable		pf_irix_udbtable
#define tcb6table		pf_irix_tcbtable	/* IRIX: one table per protocol */
#define udb6table		pf_irix_udbtable
struct inpcb *pf_irix_in_pcblookup(struct inpcbtable *, int, const void *,
	    u_int16_t, const void *, u_int16_t, int);
#define in_pcblookup(t, fa, fp, la, lp, rt) \
	pf_irix_in_pcblookup((t), AF_INET, &(fa), (fp), &(la), (lp), 0)
#define in_pcblookup_listen(t, la, lp, m, rt) \
	pf_irix_in_pcblookup((t), AF_INET, NULL, 0, &(la), (lp), 1)
#define in6_pcblookup(t, fa, fp, la, lp, rt) \
	pf_irix_in_pcblookup((t), AF_INET6, (fa), (fp), (la), (lp), 0)
#define in6_pcblookup_listen(t, la, lp, m, rt) \
	pf_irix_in_pcblookup((t), AF_INET6, NULL, 0, (la), (lp), 1)
struct inpcb	*pf_irix_in_pcbref(struct inpcb *);
#define in_pcbref(inp)		pf_irix_in_pcbref(inp)
#define in_pcbunref(inp)	pf_irix_in_pcbunref(inp)
void	pf_irix_in_pcbunref(struct inpcb *);
#define NO_PID			(-1)
struct socket;
uid_t	pf_irix_so_euid(struct socket *);
gid_t	pf_irix_so_egid(struct socket *);
pid_t	pf_irix_so_cpid(struct socket *);
#define PF_SO_EUID(so)		pf_irix_so_euid(so)
#define PF_SO_EGID(so)		pf_irix_so_egid(so)
#define PF_SO_CPID(so)		pf_irix_so_cpid(so)
uid_t	pf_irix_cur_ruid(void);
pid_t	pf_irix_cur_pid(void);

/* ---- mbufs ------------------------------------------------------------ */
#undef M_PREPEND
#define M_PREPEND(m, plen, how)	((m) = pf_m_prepend((m), (plen), (how)))

struct mbuf_list {			/* linked through m_act */
	struct mbuf	*ml_head;
	struct mbuf	*ml_tail;
	u_int		 ml_len;
};
#define MBUF_LIST_INITIALIZER()	{ NULL, NULL, 0 }
#define ml_init(ml)		((ml)->ml_head = (ml)->ml_tail = NULL, (ml)->ml_len = 0)
#define ml_empty(ml)		((ml)->ml_len == 0)
#define ml_len(ml)		((ml)->ml_len)
#define MBUF_LIST_FIRST(ml)	((ml)->ml_head)
#define MBUF_LIST_NEXT(m)	((m)->m_act)
#define MBUF_LIST_FOREACH(ml, m) \
	for ((m) = MBUF_LIST_FIRST(ml); (m) != NULL; (m) = MBUF_LIST_NEXT(m))
void		 pf_ml_enqueue(struct mbuf_list *, struct mbuf *);
struct mbuf	*pf_ml_dequeue(struct mbuf_list *);
unsigned int	 pf_ml_purge(struct mbuf_list *);
#define ml_enqueue(ml, m)	pf_ml_enqueue((ml), (m))
#define ml_dequeue(ml)		pf_ml_dequeue(ml)
#define ml_purge(ml)		pf_ml_purge(ml)

/* mbuf tags (IPv6 refragmentation only), kept aside by the layer */
struct m_tag {
	struct m_tag	*m_tag_next;
	u_int16_t	 m_tag_id;
	u_int16_t	 m_tag_len;
};
#define PACKET_TAG_PF_REASSEMBLED	0x0800
struct m_tag	*pf_m_tag_get(int, int, int);
struct m_tag	*pf_m_tag_find(struct mbuf *, int, struct m_tag *);
void		 pf_m_tag_prepend(struct mbuf *, struct m_tag *);
void		 pf_m_tag_delete(struct mbuf *, struct m_tag *);
#define m_tag_get(t, l, w)	pf_m_tag_get((t), (l), (w))
#define m_tag_find(m, t, p)	pf_m_tag_find((m), (t), (p))
#define m_tag_prepend(m, t)	pf_m_tag_prepend((m), (t))
#define m_tag_delete(m, t)	pf_m_tag_delete((m), (t))

/* ---- interface queues (pf "queue" rules are not supported) ----------- */
#define ifq_priq_ops		NULL
#define ifq_attach(q, o, a)	((void)0)

/* ---- scheduler ----------------------------------------------------------- */
int	pf_irix_should_yield(void);
void	pf_irix_yield(void);
#define sched_pause(f)		pf_irix_yield()
#define preempt()		pf_irix_yield()

/* ---- byte order (big-endian MIPS) ------------------------------------- */
#define htobe64(x)		((u_int64_t)(x))
#define betoh64(x)		((u_int64_t)(x))
#define htobe32(x)		((u_int32_t)(x))
#define betoh32(x)		((u_int32_t)(x))
#define htobe16(x)		((u_int16_t)(x))
#define betoh16(x)		((u_int16_t)(x))

u_int16_t	pf_irix_ip_randomid(void);
#define ip_randomid()		pf_irix_ip_randomid()

/* ---- misc ---------------------------------------------------------------- */
#ifndef TCPS_HAVEESTABLISHED
#define TCPS_HAVEESTABLISHED(s)	((s) >= TCPS_ESTABLISHED)
#endif
#define atop(x)			((unsigned long)(x) / _PAGESZ)
#define in_baddynamic(port, proto)	0
#define rtable_exists(id)	((id) == 0)
#define rtable_l2(id)		0
#define rtisvalid(rt)		(((rt)->rt_flags & RTF_UP) != 0)
#define rtlabel_name2id(name)	0	/* route labels refused (EBUSY) */
#define rtlabel_id2name(id, b, l) ((const char *)NULL)
#define rtlabel_unref(id)	((void)0)
#define sysctl_rdstruct(o, ol, n, p, l)	EOPNOTSUPP	/* no sysctl: ioctl only */

/* ---- checksums ------------------------------------------------------- */
extern int	in_cksum(struct mbuf *, int);	/* IRIX kernel */
int	in4_cksum(struct mbuf *, u_int8_t, int, int);	/* upstream, imported */
int	in6_cksum(struct mbuf *, uint8_t, uint32_t, uint32_t);
void	pf_irix_in_hdr_cksum_out(struct mbuf *, struct ifnet *);
void	pf_irix_in_proto_cksum_out(struct mbuf *, struct ifnet *);
void	pf_irix_in6_proto_cksum_out(struct mbuf *, struct ifnet *);
#define in_hdr_cksum_out(m, ifp)	pf_irix_in_hdr_cksum_out((m), (ifp))
#define in_proto_cksum_out(m, ifp)	pf_irix_in_proto_cksum_out((m), (ifp))
#define in6_proto_cksum_out(m, ifp)	pf_irix_in6_proto_cksum_out((m), (ifp))
int	pf_irix_in_mask2len(struct in_addr *);
int	pf_irix_in6_mask2len(struct in6_addr *, u_char *);
#define in_mask2len(m)			pf_irix_in_mask2len(m)
#define in6_mask2len(m, l)		pf_irix_in6_mask2len((m), (l))
int	inet_nat64(int, const void *, void *, const void *, u_int8_t);
int	inet_nat46(int, const void *, void *, const void *, u_int8_t);

/* ---- output helpers ------------------------------------------------------ */
/*
 * ip_send()/ip6_send(): PF calls them with its locks held (TCP RST,
 * syncookies); the layer queues the packet for the pftask thread, which
 * calls ip_output/ip6_output, as OpenBSD queues it for softnet.
 */
void	pf_irix_ip_send(struct mbuf *);
void	pf_irix_ip6_send(struct mbuf *);
int	pf_irix_ip_fragment(struct mbuf *, struct mbuf_list *, struct ifnet *, u_long);
int	pf_irix_ip6_fragment(struct mbuf *, struct mbuf_list *, int, u_char, u_long);
int	pf_irix_frag6_deletefraghdr(struct mbuf *, int);
int	pf_irix_if_output_tso(struct ifnet *, struct mbuf **, struct sockaddr *,
	    struct rtentry *, u_int);
int	pf_irix_if_output_ml(struct ifnet *, struct mbuf_list *, struct sockaddr *,
	    struct rtentry *);
int	pf_irix_if_enqueue(struct ifnet *, struct mbuf *);
#define ip_send(m)			pf_irix_ip_send(m)
#define ip6_send(m)			pf_irix_ip6_send(m)
#define ip_fragment(m, ml, ifp, mtu)	pf_irix_ip_fragment((m), (ml), (ifp), (mtu))
#define ip6_fragment(m, ml, h, p, mtu)	pf_irix_ip6_fragment((m), (ml), (h), (p), (mtu))
#define frag6_deletefraghdr(m, off)	pf_irix_frag6_deletefraghdr((m), (off))
#define if_output_tso(ifp, mp, d, rt, mtu) pf_irix_if_output_tso((ifp), (mp), (d), (rt), (mtu))
#define if_output_ml(ifp, ml, d, rt)	pf_irix_if_output_ml((ifp), (ml), (d), (rt))
#define if_enqueue(ifp, m)		pf_irix_if_enqueue((ifp), (m))

#endif /* _PF_IRIX_NET_H_ */
