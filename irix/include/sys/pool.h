/*
 * IRIX port of PF: OpenBSD pool(9) on IRIX kmem zones.
 *
 * The zone is created on the first pool_get() (kmem_zone_init may
 * sleep: pool_init() runs at attach, where that is allowed, but the
 * pf_osfp/pfctl user-level build also includes this file).  The counts
 * and the hard limit of OpenBSD pools are kept here.
 */
#ifndef _PF_IRIX_SYS_POOL_H_
#define _PF_IRIX_SYS_POOL_H_

#include <sys/types.h>

struct zone;

struct pool {
	struct zone	*pr_zone;
	const char	*pr_wchan;
	size_t		 pr_size;
	unsigned int	 pr_align;
	int		 pr_ipl;
	volatile unsigned int pr_nout;		/* items allocated */
	unsigned int	 pr_hardlimit;
	unsigned int	 pr_hiwat;
	const char	*pr_hardlimit_warning;
	unsigned long	 pr_nget, pr_nfail, pr_nput;
};

struct pool_allocator;

/* pool_get() flags */
#define PR_WAITOK	0x0001
#define PR_NOWAIT	0x0002
#define PR_LIMITFAIL	0x0004
#define PR_ZERO		0x0008
/* pool_init() flags */
#define PR_WANTED	0x0100
#define PR_RWLOCK	0x0010

/* Interrupt priority levels: only recorded. */
#define IPL_NONE	0
#define IPL_SOFTCLOCK	1
#define IPL_SOFTNET	2
#define IPL_BIO		3
#define IPL_NET		4
#define IPL_TTY		5
#define IPL_VM		6
#define IPL_CLOCK	7
#define IPL_HIGH	8
#define IPL_MPFLOOR	IPL_TTY
#define IPL_MPSAFE	0x100

void	 pf_pool_init(struct pool *, size_t, unsigned int, int, int,
	    const char *, struct pool_allocator *);
void	 pf_pool_destroy(struct pool *);
void	*pf_pool_get(struct pool *, int);
void	 pf_pool_put(struct pool *, void *);
int	 pf_pool_sethardlimit(struct pool *, unsigned int);
void	 pf_pool_sethiwat(struct pool *, int);

#define pool_init(pp, sz, al, ipl, fl, wchan, pa) \
	pf_pool_init((pp), (sz), (al), (ipl), (fl), (wchan), (pa))
#define pool_destroy(pp)		pf_pool_destroy(pp)
#define pool_get(pp, fl)		pf_pool_get((pp), (fl))
#define pool_put(pp, v)			pf_pool_put((pp), (v))
#define pool_sethardlimit(pp, n)	pf_pool_sethardlimit((pp), (n))
#define pool_sethiwat(pp, n)		pf_pool_sethiwat((pp), (n))
#define pool_setlowat(pp, n)		((void)0)
#define pool_setipl(pp, ipl)		((pp)->pr_ipl = (ipl))

#endif
