/*
 * pf_compat.h: the OpenBSD kernel interfaces PF uses, on IRIX 6.5 (IP30).
 *
 * Included by the shadow <sys/param.h> when building the module
 * (-D_KERNEL -DPF_IRIX), so it comes right after the real sys/param.h and
 * before anything else: it only declares macros, prototypes with
 * incomplete structure types and small types.  Definitions that need the
 * full IRIX structures live in the shadow headers (net/if_var.h ...) and
 * in pf_irix_kern.c / pf_irix_mbuf.c / pf_irix_if.c.
 * See PORTAGE.md for the map of every interface.
 */
#ifndef _PF_COMPAT_H_
#define _PF_COMPAT_H_

#include <sys/types.h>
#include <netinet/in_systm.h>	/* n_long, n_time: IRIX netinet/ip.h needs them */
#include <sys/endian.h>		/* htonl...: identities, big-endian */

typedef __uint64_t	u_int64_t;	/* IRIX has uint64_t, not u_int64_t */
typedef __int64_t	quad_t;
typedef __uint64_t	u_quad_t;
#ifndef __P
#define __P(args)	args	/* same spelling as IRIX netinet/ip6_var.h */
#endif
#define RTLABEL_LEN	32	/* OpenBSD net/route.h; route labels unused */

/* ---- cdefs.h ---------------------------------------------------------- */
#ifndef __attribute__
#define __attribute__(x)		/* MIPSpro has no GNU attributes */
#endif
#define __packed
#define __aligned(x)
#define __unused
#define __used
#define __dead
#define __predict_true(e)		(e)
#define __predict_false(e)		(e)
#define __BEGIN_DECLS
#define __END_DECLS
#define __KERNEL_RCSID(n, s)
#define __DECONST(t, p)			((t)(__psunsigned_t)(const void *)(p))
#define __UNCONST(p)			((void *)(__psunsigned_t)(const void *)(p))
#ifndef __CONCAT
#define __CONCAT(x, y)			x ## y
#endif
#ifndef __STRING
#define __STRING(x)			#x
#endif
#define __bounded(x)
#define __nonnull(x)
#define __returns_twice
#define __only_inline			static __inline
#ifndef __func__
/* MIPSpro c99 has __func__ */
#endif
#define CACHELINESIZE			128	/* R10000/R12000 secondary line */

/* ---- sys/param.h, sys/systm.h ---------------------------------------- */
#define nitems(a)			(sizeof(a) / sizeof((a)[0]))
#define SET(t, f)			((t) |= (f))
#define CLR(t, f)			((t) &= ~(f))
#define ISSET(t, f)			((t) & (f))
#ifndef MIN
#define MIN(a, b)			(((a) < (b)) ? (a) : (b))
#endif
#ifndef MAX
#define MAX(a, b)			(((a) > (b)) ? (a) : (b))
#endif
#define imax(a, b)			((int)(a) > (int)(b) ? (int)(a) : (int)(b))
#define imin(a, b)			((int)(a) < (int)(b) ? (int)(a) : (int)(b))
#define lmin(a, b)			((long)(a) < (long)(b) ? (long)(a) : (long)(b))
#define ulmin(a, b)			((u_long)(a) < (u_long)(b) ? (u_long)(a) : (u_long)(b))
/* min() and max(): IRIX's own functions (int, sys/systm.h) */
#define ALIGNED_POINTER(p, t)		((((__psunsigned_t)(p)) & (sizeof(t) - 1)) == 0)
#define SEC_TO_NSEC(s)			((uint64_t)(s) * 1000000000ULL)
#define MSEC_TO_NSEC(ms)		((uint64_t)(ms) * 1000000ULL)
#define READ_ONCE(x)			(x)	/* no typeof in MIPSpro */
#define WRITE_ONCE(x, v)		((x) = (v))
#define membar_producer()		((void)0)
#define membar_consumer()		((void)0)
#define membar_sync()			((void)0)

void	pf_panic(const char *, ...);
void	pf_assert_fail(const char *, const char *, int);
#define KASSERT(e)	((e) ? (void)0 : pf_assert_fail(#e, __FILE__, __LINE__))
#define KASSERTMSG(e, msg, ...)	KASSERT(e)
#define KDASSERT(e)			((void)0)
/* compile-time assertion: a negative array size stops the build */
#define CTASSERT(x)			_CTASSERT(x, __LINE__)
#define _CTASSERT(x, y)			__CTASSERT(x, y)
#define __CTASSERT(x, y)		typedef char __assert ## y[(x) ? 1 : -1]
void	pf_splassert_fail(int, int, const char *);
#define splassert_fail(w, h, f)		pf_splassert_fail((w), (h), (f))
#define splassert(ipl)			((void)0)
#define splsoftassert(ipl)		((void)0)
/* panic(): IRIX's own (sys/systm.h), same use */
void	pf_unhandled_af(int);
#define unhandled_af(af)		pf_unhandled_af(af)

/* The network lock of OpenBSD: PF's own, see pf_irix_kern.c. */
struct rwlock;
extern struct rwlock pf_irix_netlock;
#define NET_LOCK()		rw_enter_write(&pf_irix_netlock)
#define NET_UNLOCK()		rw_exit_write(&pf_irix_netlock)
#define NET_LOCK_SHARED()	rw_enter_read(&pf_irix_netlock)
#define NET_UNLOCK_SHARED()	rw_exit_read(&pf_irix_netlock)
#define NET_ASSERT_LOCKED()	KASSERT(rw_status(&pf_irix_netlock) != 0)
#define NET_ASSERT_LOCKED_EXCLUSIVE() \
				KASSERT(rw_status(&pf_irix_netlock) == RW_WRITE)
#define NET_ASSERT_UNLOCKED()	((void)0)
/* KERNEL_LOCK: IRIX has no big lock */
#define KERNEL_LOCK()		((void)0)
#define KERNEL_UNLOCK()		((void)0)
#define KERNEL_ASSERT_LOCKED()	((void)0)
#define smr_read_enter()	((void)0)
#define smr_read_leave()	((void)0)
#define smr_barrier()		((void)0)
#define SMR_ASSERT_CRITICAL()	((void)0)

/* ---- byte order: OpenBSD sys/endian.h (big-endian host) ------------- */
#define swap16(x)	((u_int16_t)((((x) & 0xffU) << 8) | (((x) >> 8) & 0xffU)))
#define swap32(x)	((u_int32_t)((((x) & 0xffU) << 24) | (((x) & 0xff00U) << 8) | \
			    (((x) >> 8) & 0xff00U) | (((x) >> 24) & 0xffU)))
#define swap64(x)	((u_int64_t)swap32((u_int32_t)(x)) << 32 | \
			    swap32((u_int32_t)((u_int64_t)(x) >> 32)))
#define htole16(x)	swap16(x)
#define htole32(x)	swap32(x)
#define htole64(x)	swap64(x)
#define letoh16(x)	swap16(x)
#define letoh32(x)	swap32(x)
#define letoh64(x)	swap64(x)
#define htolem32(p, v)	(*(u_int32_t *)(p) = swap32(v))
#define htolem64(p, v)	(*(u_int64_t *)(p) = swap64(v))
#define lemtoh32(p)	swap32(*(const u_int32_t *)(p))
#define lemtoh64(p)	swap64(*(const u_int64_t *)(p))
void	explicit_bzero(void *, size_t);
/* IPv6 scope embedded in the address (KAME), for in6_cksum.c and PF */
#define IN6_IS_SCOPE_EMBED(a)	(IN6_IS_ADDR_LINKLOCAL(a) || \
				 IN6_IS_ADDR_MC_LINKLOCAL(a) || \
				 IN6_IS_ADDR_MC_NODELOCAL(a))

/* ---- C99 bool (MIPSpro c99 has _Bool) ------------------------------ */
#define bool				_Bool
#define true				1
#define false				0
#define DIAGNOSTIC			1	/* as in OpenBSD GENERIC: KASSERT active */

/* ---- syslog(9), printf --------------------------------------------- */
#define LOG_EMERG	0
#define LOG_ALERT	1
#define LOG_CRIT	2
#define LOG_ERR		3
#define LOG_WARNING	4
#define LOG_NOTICE	5
#define LOG_INFO	6
#define LOG_DEBUG	7
/*
 * log(): PF's own (width, %ll, %z: the IRIX kernel printf has none), with
 * the prototype IRIX netinet/ip6_var.h gives log(), which this renames.
 */
extern void pf_log(int level, char *fmt, ...);
#define log				pf_log
void	pf_addlog(const char *, ...);
#define addlog				pf_addlog
int	pf_snprintf(char *, size_t, const char *, ...);
#define snprintf			pf_snprintf

/* ---- time ------------------------------------------------------------ */
struct timeval;
struct timespec;
time_t		pf_getuptime(void);
time_t		pf_gettime(void);
uint64_t	pf_getnsecuptime(void);
void		pf_getmicrouptime(struct timeval *);
void		pf_nanouptime(struct timespec *);
void		pf_microuptime(struct timeval *);
#define getuptime()			pf_getuptime()
#define gettime()			pf_gettime()
#define getnsecuptime()			pf_getnsecuptime()
#define getmicrouptime(tv)		pf_getmicrouptime(tv)
#define microuptime(tv)			pf_microuptime(tv)
#define nanouptime(ts)			pf_nanouptime(ts)
#define timersub(a, b, r) do {						\
	(r)->tv_sec = (a)->tv_sec - (b)->tv_sec;			\
	(r)->tv_usec = (a)->tv_usec - (b)->tv_usec;			\
	if ((r)->tv_usec < 0) { (r)->tv_sec--; (r)->tv_usec += 1000000; } \
} while (0)

/* ---- random (IRIX kernel Yarrow, rand.a) ------------------------------ */
u_int32_t	pf_arc4random(void);
void		pf_arc4random_buf(void *, size_t);
u_int32_t	pf_arc4random_uniform(u_int32_t);
#define arc4random()			pf_arc4random()
#define arc4random_buf(b, n)		pf_arc4random_buf((b), (n))
#define arc4random_uniform(u)		pf_arc4random_uniform(u)

/* ---- strings (OpenBSD libkern, compiled into the module) ------------- */
size_t	strlcpy(char *, const char *, size_t);
size_t	strlcat(char *, const char *, size_t);
size_t	strnlen(const char *, size_t);

/* ---- atomics: IRIX sys/atomic_ops.h (functions with R10K_LLSC_WAR) ---- */
#include <sys/atomic_ops.h>
#define atomic_load_int(p)		(*(volatile u_int *)(p))
#define atomic_load_long(p)		(*(volatile u_long *)(p))
#define atomic_store_int(p, v)		(*(volatile u_int *)(p) = (v))
#define atomic_inc_int(p)		((void)atomicAddUint((volatile uint *)(p), 1))
#define atomic_dec_int(p)		((void)atomicAddUint((volatile uint *)(p), (uint)-1))
#define atomic_inc_int_nv(p)		atomicAddUint((volatile uint *)(p), 1)
#define atomic_dec_int_nv(p)		atomicAddUint((volatile uint *)(p), (uint)-1)
#define atomic_add_int(p, v)		((void)atomicAddUint((volatile uint *)(p), (v)))
#define atomic_sub_int(p, v)		((void)atomicAddUint((volatile uint *)(p), -(uint)(v)))
#define atomic_inc_long(p)		((void)atomicAddLong((volatile long *)(p), 1L))
#define atomic_dec_long(p)		((void)atomicAddLong((volatile long *)(p), -1L))
#define atomic_setbits_int(p, b)	((void)atomicSetUint((volatile uint *)(p), (b)))
#define atomic_clearbits_int(p, b)	((void)atomicClearUint((volatile uint *)(p), (b)))
/* compare-and-swap returning the value found, as in OpenBSD */
u_int	pf_atomic_cas_uint(volatile u_int *, u_int, u_int);
void	*pf_atomic_cas_ptr(volatile void *, void *, void *);
#define atomic_cas_uint(p, o, n)	pf_atomic_cas_uint((p), (o), (n))
#define atomic_cas_ptr(p, o, n)		pf_atomic_cas_ptr((p), (void *)(o), (void *)(n))

/* ---- mbufs: what IRIX mbufs lack -------------------------------------- */
struct mbuf;
struct pf_state_key;
struct inpcb;

struct pkthdr_pf {			/* as in OpenBSD sys/mbuf.h */
	struct pf_state_key *statekey;
	struct inpcb	*inp;
	u_int32_t	 qid;
	u_int16_t	 tag;
	u_int16_t	 delay;
	u_int8_t	 flags;
	u_int8_t	 routed;
	u_int8_t	 prio;
	u_int8_t	 pad[1];
};
#define PF_TAG_GENERATED		0x01
#define PF_TAG_SYNCOOKIE_RECREATED	0x02
#define PF_TAG_TRANSLATE_LOCALHOST	0x04
#define PF_TAG_DIVERTED			0x08
#define PF_TAG_DIVERTED_PACKET		0x10
#define PF_TAG_REROUTE			0x20
#define PF_TAG_REFRAGMENTED		0x40
#define PF_TAG_PROCESSED		0x80

/*
 * The packet header of OpenBSD, kept aside by the IRIX layer for each
 * mbuf chain PF is working on (PF_PKTHDR(m), see transform.pl).
 */
struct pf_irix_pkthdr {
	int		 len;		/* total length, kept up to date */
	u_int		 ph_rtableid;	/* always 0: no routing domains */
	u_int		 ph_ifidx;
	u_int16_t	 ph_flowid;
	u_int16_t	 csum_flags;
	u_int16_t	 ph_mss;
	u_int8_t	 ph_loopcnt;
	struct pkthdr_pf pf;
};
struct pf_irix_pkthdr *pf_irix_pkthdr(struct mbuf *);
#define PF_PKTHDR(m)			(*pf_irix_pkthdr(m))

/* csum_flags, OpenBSD values (the side header only) */
#define M_IPV4_CSUM_OUT		0x0001
#define M_TCP_CSUM_OUT		0x0002
#define M_UDP_CSUM_OUT		0x0004
#define M_IPV4_CSUM_IN_OK	0x0008
#define M_IPV4_CSUM_IN_BAD	0x0010
#define M_TCP_CSUM_IN_OK	0x0020
#define M_TCP_CSUM_IN_BAD	0x0040
#define M_UDP_CSUM_IN_OK	0x0080
#define M_UDP_CSUM_IN_BAD	0x0100
#define M_ICMP_CSUM_OUT		0x0200
#define M_ICMP_CSUM_IN_OK	0x0400
#define M_ICMP_CSUM_IN_BAD	0x0800
#define M_FLOWID		0x4000

#define M_COPYALL		1000000000
#define M_PKTHDR		0	/* every IRIX mbuf may start a packet */

int		 pf_m_copyback(struct mbuf *, int, int, const void *, int);
void		 pf_m_copydata(struct mbuf *, int, int, void *);
struct mbuf	*pf_m_getptr(struct mbuf *, int, int *);
struct mbuf	*pf_m_split(struct mbuf *, int, int);
struct mbuf	*pf_m_copym(struct mbuf *, int, int, int);
struct mbuf	*pf_m_dup_pkt(struct mbuf *, unsigned int, int);
struct mbuf	*pf_m_gethdr(int, int);
struct mbuf	*pf_m_prepend(struct mbuf *, int, int);
void		 pf_m_calchdrlen(struct mbuf *);
struct mbuf	*pf_m_removehdr(struct mbuf *);
#define m_copyback(m, o, l, c, w)	pf_m_copyback((m), (o), (l), (c), (w))
#define m_copydata(m, o, l, c)		pf_m_copydata((m), (o), (l), (c))
#define m_getptr(m, l, o)		pf_m_getptr((m), (l), (o))
#define m_split(m, l, w)		pf_m_split((m), (l), (w))
#define m_copym(m, o, l, w)		pf_m_copym((m), (o), (l), (w))
#define m_dup_pkt(m, a, w)		pf_m_dup_pkt((m), (a), (w))
#define m_gethdr(w, t)			pf_m_gethdr((w), (t))
#define m_calchdrlen(m)			pf_m_calchdrlen(m)
#define m_removehdr(m)			pf_m_removehdr(m)
#define M_PREPEND(m, plen, how) do {					\
	(m) = pf_m_prepend((m), (plen), (how));				\
} while (0)

/* mbuf tags: see pf_irix_net.h */

/* ---- interfaces: members IRIX's struct ifnet lacks ----------------- */
struct ifnet;
struct inpcb;
struct pfi_kif;
struct ifg_list_head;
const char	*pf_irix_if_xname(struct ifnet *);
struct pfi_kif	**pf_irix_if_kifp(struct ifnet *);
struct ifg_list_head *pf_irix_if_groups(struct ifnet *);
struct pf_state_key **pf_irix_inp_skp(struct inpcb *);
#define PF_IF_XNAME(ifp)		(pf_irix_if_xname(ifp))
#define PF_IF_KIF(ifp)			(*(caddr_t *)pf_irix_if_kifp(ifp))
#define PF_IF_GROUPS(ifp)		(*pf_irix_if_groups(ifp))
#define PF_INP_SK(inp)			(*pf_irix_inp_skp(inp))

#include <pf_ioccom.h>		/* OpenBSD DIOC* encoding */

#endif /* _PF_COMPAT_H_ */
