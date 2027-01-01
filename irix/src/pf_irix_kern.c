/*
 * pf_irix_kern.c: the OpenBSD kernel services PF uses, on IRIX 6.5.
 *
 * Locks, timeouts and tasks, pools and malloc, counters, time, randomness,
 * assertions and a bounded printf for log/addlog/snprintf.
 * pf_irix_kern_init() must run first at module load, and
 * pf_irix_kern_fini() last at unload (see pf_irix.c).
 *
 * Context (measured by the step 2 prototype, proto/NOTES.md): PF is
 * entered at spl0 on a kernel stack, from netproc interrupt threads,
 * processes (output, ioctl) or the pftask thread below: sleeping locks
 * may be taken everywhere PF takes an rwlock.
 */
#include <sys/types.h>
#include <sys/param.h>
#include <sys/systm.h>
#include <sys/errno.h>
#include <sys/kmem.h>
#include <sys/sema.h>
#include <sys/ddi.h>
#include <sys/kthread.h>
#include <sys/cred.h>
#include <sys/time.h>
#include <sys/atomic_ops.h>
#include <stdarg.h>

#include <sys/mutex.h>
#include <sys/rwlock.h>
#include <sys/timeout.h>
#include <sys/pool.h>
#include <sys/percpu.h>
#include <sys/pclock.h>
#include <sys/malloc.h>

/* IRIX kernel functions without a public prototype */
extern u_int	read_random(void *, u_int);
extern int	sthread_create(char *, caddr_t, uint_t, uint_t, uint_t, uint_t,
		    void (*)(), void *, void *, void *, void *);
extern void	sthread_exit(void);
extern int	netthread_pri;

/*
 * The layer's own locks: lazy initialisation of PF's static mutexes
 * (spinlock, usable anywhere) and rwlocks (IRIX mutex, may sleep).
 */
static lock_t		pf_irix_initlock;
static mutex_t		pf_irix_rwinit;
static int		pf_irix_up;

/* OpenBSD's NET_LOCK: PF's own (ioctl: write, packets: read) */
struct rwlock		pf_irix_netlock = RWLOCK_INITIALIZER("pfnetlock");

/* ====================================================================== */
/* mutex(9) */

static void
pf_mtx_lazy(struct mutex *m)
{
	int s;

	if (m->mtx_inited)
		return;
	s = mutex_spinlock(&pf_irix_initlock);
	if (!m->mtx_inited) {
		spinlock_init(&m->mtx_lock, "pfmtx");
		m->mtx_owner = NULL;
		m->mtx_inited = 1;
	}
	mutex_spinunlock(&pf_irix_initlock, s);
}

void
pf_mtx_init(struct mutex *m, int ipl)
{
	spinlock_init(&m->mtx_lock, "pfmtx");
	m->mtx_ipl = ipl;
	m->mtx_owner = NULL;
	m->mtx_s = 0;
	m->mtx_inited = 1;
}

void
pf_mtx_enter(struct mutex *m)
{
	int s;

	pf_mtx_lazy(m);
	s = mutex_spinlock(&m->mtx_lock);
	m->mtx_s = s;
	m->mtx_owner = curthreadp;
}

int
pf_mtx_enter_try(struct mutex *m)
{
	/* only used by PF on paths IRIX does not reach: block instead */
	pf_mtx_enter(m);
	return (1);
}

void
pf_mtx_leave(struct mutex *m)
{
	int s = m->mtx_s;

	m->mtx_owner = NULL;
	mutex_spinunlock(&m->mtx_lock, s);
}

int
pf_mtx_owned(struct mutex *m)
{
	return (m->mtx_inited && m->mtx_owner == curthreadp);
}

static void
pf_mtx_destroy(struct mutex *m)
{
	if (m->mtx_inited) {
		spinlock_destroy(&m->mtx_lock);
		m->mtx_inited = 0;
	}
}

/* ====================================================================== */
/* rwlock(9) on mrlocks */

static void
pf_rw_lazy(struct rwlock *rw)
{
	if (rw->rwl_init)
		return;
	mutex_lock(&pf_irix_rwinit, PZERO);
	if (!rw->rwl_init) {
		mrlock_init(&rw->rwl_mr, MRLOCK_DEFAULT,
		    (char *)(rw->rwl_name != NULL ? rw->rwl_name : "pfrw"), -1);
		rw->rwl_owner = NULL;
		rw->rwl_readers = 0;
		rw->rwl_init = 1;
	}
	mutex_unlock(&pf_irix_rwinit);
}

void
pf_rw_init(struct rwlock *rw, const char *name)
{
	rw->rwl_name = name;
	rw->rwl_init = 0;
	pf_rw_lazy(rw);
}

void
pf_rw_enter_read(struct rwlock *rw)
{
	pf_rw_lazy(rw);
	mraccess(&rw->rwl_mr);
	atomicAddInt(&rw->rwl_readers, 1);
}

void
pf_rw_enter_write(struct rwlock *rw)
{
	pf_rw_lazy(rw);
	mrupdate(&rw->rwl_mr);
	rw->rwl_owner = curthreadp;
}

void
pf_rw_exit_read(struct rwlock *rw)
{
	atomicAddInt(&rw->rwl_readers, -1);
	mrunlock(&rw->rwl_mr);
}

void
pf_rw_exit_write(struct rwlock *rw)
{
	rw->rwl_owner = NULL;
	mrunlock(&rw->rwl_mr);
}

void
pf_rw_exit(struct rwlock *rw)
{
	if (rw->rwl_owner == curthreadp)
		pf_rw_exit_write(rw);
	else
		pf_rw_exit_read(rw);
}

int
pf_rw_enter(struct rwlock *rw, int flags)
{
	int op = (int)(flags & RW_OPMASK);

	pf_rw_lazy(rw);
	switch (op) {
	case RW_WRITE:
		if (flags & RW_NOSLEEP) {
			if (!mrtryupdate(&rw->rwl_mr))
				return (EBUSY);
		} else
			mrupdate(&rw->rwl_mr);
		rw->rwl_owner = curthreadp;
		return (0);
	case RW_READ:
		if (flags & RW_NOSLEEP) {
			if (!mrtryaccess(&rw->rwl_mr))
				return (EBUSY);
		} else
			mraccess(&rw->rwl_mr);
		atomicAddInt(&rw->rwl_readers, 1);
		return (0);
	case RW_DOWNGRADE:
		KASSERT(rw->rwl_owner == curthreadp);
		rw->rwl_owner = NULL;
		atomicAddInt(&rw->rwl_readers, 1);
		mrdemote(&rw->rwl_mr);
		return (0);
	}
	panic("pf: rw_enter: bad flags 0x%x", flags);
	return (EINVAL);
}

int
pf_rw_status(struct rwlock *rw)
{
	if (!rw->rwl_init)
		return (0);
	if (rw->rwl_owner == curthreadp)
		return (RW_WRITE);
	if (mrislocked_update(&rw->rwl_mr))
		return (RW_WRITE_OTHER);
	if (rw->rwl_readers > 0)
		return (RW_READ);
	return (0);
}

static void
pf_rw_destroy(struct rwlock *rw)
{
	if (rw->rwl_init) {
		mrfree(&rw->rwl_mr);
		rw->rwl_init = 0;
	}
}

/* ====================================================================== */
/* timeout(9) and task(9): run by the pftask thread */

static lock_t			pf_tq_lock;
static sv_t			pf_tq_sv;	/* work for pftask */
static TAILQ_HEAD(, timeout)	pf_tq_timeouts = TAILQ_HEAD_INITIALIZER(pf_tq_timeouts);
static TAILQ_HEAD(, task)	pf_tq_tasks = TAILQ_HEAD_INITIALIZER(pf_tq_tasks);
static struct timeout		*pf_tq_all;	/* every timeout used */
static volatile int		pf_tq_stop, pf_tq_running;
static void			*pf_tq_current;	/* running timeout/task */

/* the OpenBSD queues PF names: all served by pftask */
struct taskq { int tq_dummy; };
static struct taskq		pf_irix_tq;
struct taskq *const systq = &pf_irix_tq;
struct taskq *const systqmp = &pf_irix_tq;
struct taskq *const net_tq_pf = &pf_irix_tq;

/* mbufs queued by ip_send()/ip6_send() (pf_irix_net.c) */
void	(*pf_irix_sendq_run)(void);
volatile int pf_irix_sendq_pending;

void
pf_irix_tq_wakeup(void)
{
	int s = mutex_spinlock(&pf_tq_lock);

	sv_signal(&pf_tq_sv);
	mutex_spinunlock(&pf_tq_lock, s);
}

static void
pf_timeout_register(struct timeout *to)
{
	/* pf_tq_lock held */
	if (!(to->to_flags & TIMEOUT_KNOWN)) {
		to->to_flags |= TIMEOUT_KNOWN;
		to->to_allnext = pf_tq_all;
		pf_tq_all = to;
	}
}

void
pf_timeout_set(struct timeout *to, void (*f)(void *), void *arg)
{
	int s = mutex_spinlock(&pf_tq_lock);

	to->to_func = f;
	to->to_arg = arg;
	pf_timeout_register(to);
	mutex_spinunlock(&pf_tq_lock, s);
}

/* itimeout() handler: queue the timeout for pftask, nothing else */
static void
pf_timeout_fire(struct timeout *to, long gen)
{
	int s = mutex_spinlock(&pf_tq_lock);

	if ((to->to_flags & TIMEOUT_PENDING) && to->to_gen == (unsigned)gen) {
		to->to_flags &= ~TIMEOUT_PENDING;
		to->to_id = 0;
		if (!(to->to_flags & TIMEOUT_QUEUED)) {
			to->to_flags |= TIMEOUT_QUEUED;
			TAILQ_INSERT_TAIL(&pf_tq_timeouts, to, to_list);
		}
		sv_signal(&pf_tq_sv);
	}
	mutex_spinunlock(&pf_tq_lock, s);
}

int
pf_timeout_add(struct timeout *to, int ticks)
{
	toid_t old, id;
	unsigned int gen;
	int s, ret;

	if (ticks < 1)
		ticks = 1;
	s = mutex_spinlock(&pf_tq_lock);
	pf_timeout_register(to);
	ret = !(to->to_flags & (TIMEOUT_PENDING | TIMEOUT_QUEUED));
	old = to->to_id;
	to->to_id = 0;
	if (to->to_flags & TIMEOUT_QUEUED) {
		TAILQ_REMOVE(&pf_tq_timeouts, to, to_list);
		to->to_flags &= ~TIMEOUT_QUEUED;
	}
	if (pf_tq_stop) {
		to->to_flags &= ~TIMEOUT_PENDING;
		mutex_spinunlock(&pf_tq_lock, s);
		if (old)
			untimeout(old);
		return (0);
	}
	to->to_flags |= TIMEOUT_PENDING;
	gen = ++to->to_gen;
	mutex_spinunlock(&pf_tq_lock, s);

	if (old)
		untimeout(old);
	id = itimeout((void (*)())pf_timeout_fire, to, (long)ticks, plbase,
	    (long)gen);

	s = mutex_spinlock(&pf_tq_lock);
	if (to->to_gen == gen && (to->to_flags & TIMEOUT_PENDING)) {
		to->to_id = id;
		id = 0;
	}
	mutex_spinunlock(&pf_tq_lock, s);
	if (id)				/* superseded meanwhile */
		untimeout(id);
	return (ret);
}

int
pf_timeout_add_sec(struct timeout *to, int secs)
{
	if (secs > 0x7fffffff / HZ)
		secs = 0x7fffffff / HZ;
	return (pf_timeout_add(to, secs * HZ));
}

int
pf_timeout_add_msec(struct timeout *to, int msecs)
{
	long t = ((long)msecs * HZ + 999) / 1000;

	return (pf_timeout_add(to, t > 0x7fffffff ? 0x7fffffff : (int)t));
}

int
pf_timeout_del(struct timeout *to)
{
	toid_t old;
	int s, ret;

	s = mutex_spinlock(&pf_tq_lock);
	ret = (to->to_flags & (TIMEOUT_PENDING | TIMEOUT_QUEUED)) != 0;
	to->to_flags &= ~TIMEOUT_PENDING;
	to->to_gen++;
	if (to->to_flags & TIMEOUT_QUEUED) {
		TAILQ_REMOVE(&pf_tq_timeouts, to, to_list);
		to->to_flags &= ~TIMEOUT_QUEUED;
	}
	old = to->to_id;
	to->to_id = 0;
	mutex_spinunlock(&pf_tq_lock, s);
	if (old)
		untimeout(old);
	return (ret);
}

int
pf_timeout_pending(struct timeout *to)
{
	return ((to->to_flags & (TIMEOUT_PENDING | TIMEOUT_QUEUED)) != 0);
}

void
pf_task_set(struct task *t, void (*f)(void *), void *arg)
{
	t->t_func = f;
	t->t_arg = arg;
	t->t_flags = 0;
}

int
pf_task_add(struct taskq *tq, struct task *t)
{
	int s, ret = 0;

	s = mutex_spinlock(&pf_tq_lock);
	if (!(t->t_flags & TASK_ONQUEUE) && !pf_tq_stop) {
		t->t_flags |= TASK_ONQUEUE;
		TAILQ_INSERT_TAIL(&pf_tq_tasks, t, t_entry);
		sv_signal(&pf_tq_sv);
		ret = 1;
	}
	mutex_spinunlock(&pf_tq_lock, s);
	return (ret);
}

int
pf_task_del(struct taskq *tq, struct task *t)
{
	int s, ret = 0;

	s = mutex_spinlock(&pf_tq_lock);
	if (t->t_flags & TASK_ONQUEUE) {
		TAILQ_REMOVE(&pf_tq_tasks, t, t_entry);
		t->t_flags &= ~TASK_ONQUEUE;
		ret = 1;
	}
	mutex_spinunlock(&pf_tq_lock, s);
	return (ret);
}

/* the pftask thread */
static void
pf_tq_main(void *a0, void *a1, void *a2, void *a3)
{
	struct timeout *to;
	struct task *t;
	void (*f)(void *);
	void *arg;
	int s;

	for (;;) {
		s = mutex_spinlock(&pf_tq_lock);
		pf_tq_current = NULL;
		while (TAILQ_EMPTY(&pf_tq_tasks) &&
		    TAILQ_EMPTY(&pf_tq_timeouts) &&
		    !pf_irix_sendq_pending && !pf_tq_stop) {
			sv_wait(&pf_tq_sv, PZERO, &pf_tq_lock, s);
			s = mutex_spinlock(&pf_tq_lock);
		}
		if (pf_tq_stop)
			break;
		if (pf_irix_sendq_pending) {
			pf_irix_sendq_pending = 0;
			mutex_spinunlock(&pf_tq_lock, s);
			if (pf_irix_sendq_run != NULL)
				(*pf_irix_sendq_run)();
			continue;
		}
		if ((t = TAILQ_FIRST(&pf_tq_tasks)) != NULL) {
			TAILQ_REMOVE(&pf_tq_tasks, t, t_entry);
			t->t_flags &= ~TASK_ONQUEUE;
			f = t->t_func;
			arg = t->t_arg;
			pf_tq_current = t;
		} else {
			to = TAILQ_FIRST(&pf_tq_timeouts);
			TAILQ_REMOVE(&pf_tq_timeouts, to, to_list);
			to->to_flags &= ~TIMEOUT_QUEUED;
			f = to->to_func;
			arg = to->to_arg;
			pf_tq_current = to;
		}
		mutex_spinunlock(&pf_tq_lock, s);
		(*f)(arg);
	}
	pf_tq_current = NULL;
	pf_tq_running = 0;
	mutex_spinunlock(&pf_tq_lock, s);
	sthread_exit();
}

/* ====================================================================== */
/* pool(9) and malloc(9) on kmem_alloc */

/*
 * kmem_alloc rather than kmem zones: IRIX cannot destroy a zone, and a
 * zone left behind by an unloaded module would keep a name in freed
 * module memory.  kmem_alloc is backed by zones by size anyway.
 */
void
pf_pool_init(struct pool *pp, size_t size, unsigned int align, int ipl,
    int flags, const char *wchan, struct pool_allocator *pa)
{
	bzero(pp, sizeof(*pp));
	pp->pr_size = size;
	pp->pr_align = align;
	pp->pr_ipl = ipl;
	pp->pr_wchan = wchan;
}

void
pf_pool_destroy(struct pool *pp)
{
	if (pp->pr_nout != 0)
		printf("pf: pool %s destroyed with %d items out\n",
		    pp->pr_wchan, (int)pp->pr_nout);
}

void *
pf_pool_get(struct pool *pp, int flags)
{
	void *v;
	int km = (flags & PR_WAITOK) ? KM_SLEEP : KM_NOSLEEP;

	if (pp->pr_hardlimit != 0 && pp->pr_nout >= pp->pr_hardlimit) {
		pp->pr_nfail++;
		return (NULL);
	}
	v = (flags & PR_ZERO) ? kmem_zalloc(pp->pr_size, km) :
	    kmem_alloc(pp->pr_size, km);
	if (v == NULL) {
		pp->pr_nfail++;
		return (NULL);
	}
	atomicAddUint(&pp->pr_nout, 1);
	pp->pr_nget++;
	return (v);
}

void
pf_pool_put(struct pool *pp, void *v)
{
	if (v == NULL)
		return;
	kmem_free(v, pp->pr_size);
	atomicAddUint(&pp->pr_nout, (uint)-1);
	pp->pr_nput++;
}

int
pf_pool_sethardlimit(struct pool *pp, unsigned int n)
{
	pp->pr_hardlimit = n;
	return (0);
}

void
pf_pool_sethiwat(struct pool *pp, int n)
{
	pp->pr_hiwat = n;
}

/*
 * malloc(9): a header keeps the size, since some OpenBSD callers free
 * with a size of 0 and kmem_free() needs the real one.
 */
#define PF_MALLOC_HDR	16		/* keeps 16-byte alignment */
#define PF_MALLOC_MAGIC	0x70666d61UL	/* "pfma" */

void *
pf_malloc(size_t size, int type, int flags)
{
	size_t *h;
	int km = (flags & M_NOWAIT) ? KM_NOSLEEP : KM_SLEEP;

	if (size > (size_t)0x7fffffff - PF_MALLOC_HDR)
		return (NULL);
	h = (flags & M_ZERO) ? kmem_zalloc(size + PF_MALLOC_HDR, km) :
	    kmem_alloc(size + PF_MALLOC_HDR, km);
	if (h == NULL)
		return (NULL);
	h[0] = size;
	h[1] = PF_MALLOC_MAGIC;
	return ((char *)h + PF_MALLOC_HDR);
}

void *
pf_mallocarray(size_t n, size_t size, int type, int flags)
{
	if (size != 0 && n > (size_t)0x7fffffff / size)
		return (NULL);
	return (pf_malloc(n * size, type, flags));
}

void
pf_free(void *p, int type, size_t size)
{
	size_t *h;

	if (p == NULL)
		return;
	h = (size_t *)((char *)p - PF_MALLOC_HDR);
	if (h[1] != PF_MALLOC_MAGIC)
		panic("pf: free(%lx): not from pf_malloc", (long)p);
	h[1] = 0;
	kmem_free(h, h[0] + PF_MALLOC_HDR);
}

/* ====================================================================== */
/* percpu(9) counters: one shared array of uint64_t */

struct cpumem *
pf_cpumem_malloc(size_t sz, int type)
{
	return ((struct cpumem *)pf_malloc(sz, type, M_WAITOK | M_ZERO));
}

void
pf_cpumem_free(struct cpumem *cm, int type, size_t sz)
{
	pf_free(cm, type, sz);
}

struct cpumem *
pf_counters_alloc(unsigned int n)
{
	return (pf_cpumem_malloc(n * sizeof(uint64_t), M_PF));
}

void
pf_counters_free(struct cpumem *cm, unsigned int n)
{
	pf_free(cm, M_PF, n * sizeof(uint64_t));
}

void
pf_counters_read(struct cpumem *cm, uint64_t *out, unsigned int n,
    uint64_t *scratch)
{
	volatile uint64_t *c = (volatile uint64_t *)cm;
	unsigned int i;

	for (i = 0; i < n; i++)
		out[i] = c[i];
}

void
pf_counters_zero(struct cpumem *cm, unsigned int n)
{
	volatile uint64_t *c = (volatile uint64_t *)cm;
	unsigned int i;

	for (i = 0; i < n; i++)
		c[i] = 0;
}

void
pf_counters_add(struct cpumem *cm, unsigned int i, uint64_t v)
{
	atomicAddUint64((volatile uint64_t *)cm + i, v);
}

/* ====================================================================== */
/* pclock: writers serialise on a mutex, readers retry */

void
pf_pc_lock_init(struct pc_lock *pcl)
{
	pcl->pcl_gen = 0;
	pf_mtx_init(&pcl->pcl_mtx, IPL_NONE);
}

unsigned int
pf_pc_sprod_enter(struct pc_lock *pcl)
{
	unsigned int gen;

	pf_mtx_enter(&pcl->pcl_mtx);
	gen = pcl->pcl_gen + 1;		/* odd: being written */
	pcl->pcl_gen = gen;
	return (gen);
}

void
pf_pc_sprod_leave(struct pc_lock *pcl, unsigned int gen)
{
	pcl->pcl_gen = gen + 1;		/* even again */
	pf_mtx_leave(&pcl->pcl_mtx);
}

void
pf_pc_cons_enter(struct pc_lock *pcl, unsigned int *genp)
{
	unsigned int gen;

	/* writers hold a spinlock at splhi: this cannot wait long */
	while ((gen = pcl->pcl_gen) & 1)
		;
	*genp = gen;
}

int
pf_pc_cons_leave(struct pc_lock *pcl, unsigned int *genp)
{
	unsigned int gen = pcl->pcl_gen;

	if (gen == *genp)
		return (0);
	*genp = gen;
	return (1);			/* changed: read again */
}

/* ====================================================================== */
/* atomics */

u_int
pf_atomic_cas_uint(volatile u_int *p, u_int o, u_int n)
{
	u_int cur;

	for (;;) {
		cur = *p;
		if (cur != o)
			return (cur);
		if (compare_and_swap_int((int *)p, (int)o, (int)n))
			return (o);
	}
}

void *
pf_atomic_cas_ptr(volatile void *p, void *o, void *n)
{
	volatile long *lp = (volatile long *)p;
	long cur;

	for (;;) {
		cur = *lp;
		if (cur != (long)o)
			return ((void *)cur);
		if (compare_and_swap_long((long *)lp, (long)o, (long)n))
			return (o);
	}
}

/* ====================================================================== */
/* time: uptime from lbolt (ticks since boot, 32 bits) */

time_t
pf_getuptime(void)
{
	return ((time_t)((unsigned int)lbolt / HZ));
}

time_t
pf_gettime(void)
{
	return (time);
}

uint64_t
pf_getnsecuptime(void)
{
	return ((uint64_t)(unsigned int)lbolt * (1000000000ULL / HZ));
}

void
pf_microuptime(struct timeval *tv)
{
	unsigned int t = (unsigned int)lbolt;

	tv->tv_sec = t / HZ;
	tv->tv_usec = (t % HZ) * (1000000 / HZ);
}

void
pf_getmicrouptime(struct timeval *tv)
{
	pf_microuptime(tv);
}

void
pf_nanouptime(struct timespec *ts)
{
	unsigned int t = (unsigned int)lbolt;

	ts->tv_sec = t / HZ;
	ts->tv_nsec = (t % HZ) * (1000000000 / HZ);
}

/* ====================================================================== */
/* arc4random(9) on the IRIX kernel Yarrow */

void
pf_arc4random_buf(void *buf, size_t n)
{
	u_char *p = buf;
	u_int got;

	while (n > 0) {
		got = read_random(p, n > 0x10000 ? 0x10000 : (u_int)n);
		if (got == 0) {
			/* not seeded: cannot happen after boot; do not loop */
			panic("pf: read_random() returned nothing");
		}
		p += got;
		n -= got;
	}
}

u_int32_t
pf_arc4random(void)
{
	u_int32_t r;

	pf_arc4random_buf(&r, sizeof(r));
	return (r);
}

u_int32_t
pf_arc4random_uniform(u_int32_t upper)
{
	u_int32_t r, min;

	if (upper < 2)
		return (0);
	min = -upper % upper;	/* 2**32 % upper */
	do
		r = pf_arc4random();
	while (r < min);
	return (r % upper);
}

/* ====================================================================== */
/* assertions */

void
pf_assert_fail(const char *e, const char *file, int line)
{
	panic("pf: assertion \"%s\" failed: file \"%s\", line %d",
	    (char *)e, (char *)file, line);
}

void
pf_splassert_fail(int wanted, int have, const char *func)
{
	panic("pf: splassert %s: want %d have %d", (char *)func, wanted, have);
}

void
pf_unhandled_af(int af)
{
	panic("pf: unhandled af %d", af);
}

/* ====================================================================== */
/*
 * A bounded printf: the IRIX kernel has no snprintf, and its printf has
 * no field width, no precision, no %ll and no %z.
 * Flags - 0 + space #, width and precision (numbers or *), lengths
 * hh h l ll q z t j, conversions d i u o x X c s p %.
 */
struct pf_pbuf {
	char	*b;
	size_t	 size, len;
};

static void
pf_pputc(struct pf_pbuf *pb, int c)
{
	if (pb->len + 1 < pb->size)
		pb->b[pb->len] = (char)c;
	pb->len++;
}

int
pf_vsnprintf(char *buf, size_t size, const char *fmt, va_list ap)
{
	struct pf_pbuf pb;
	char num[24], *s;
	const char *digits;
	unsigned long long u;
	long long v;
	int c, left, zero, plus, space, alt, width, prec, lng, neg, base, n, i;

	pb.b = buf;
	pb.size = size;
	pb.len = 0;
	for (; (c = *fmt) != '\0'; fmt++) {
		if (c != '%') {
			pf_pputc(&pb, c);
			continue;
		}
		left = zero = plus = space = alt = 0;
		width = 0;
		prec = -1;
		lng = 0;
		for (;;) {
			c = *++fmt;
			if (c == '-')
				left = 1;
			else if (c == '0')
				zero = 1;
			else if (c == '+')
				plus = 1;
			else if (c == ' ')
				space = 1;
			else if (c == '#')
				alt = 1;
			else
				break;
		}
		if (c == '*') {
			width = va_arg(ap, int);
			if (width < 0) {
				left = 1;
				width = -width;
			}
			c = *++fmt;
		} else
			for (; c >= '0' && c <= '9'; c = *++fmt)
				width = width * 10 + (c - '0');
		if (c == '.') {
			prec = 0;
			c = *++fmt;
			if (c == '*') {
				prec = va_arg(ap, int);
				c = *++fmt;
			} else
				for (; c >= '0' && c <= '9'; c = *++fmt)
					prec = prec * 10 + (c - '0');
		}
		for (;; c = *++fmt) {
			if (c == 'h')
				lng = lng > 0 ? lng : -1;
			else if (c == 'l')
				lng++;
			else if (c == 'q' || c == 'j')
				lng = 2;
			else if (c == 'z' || c == 't')
				lng = 1;	/* size_t, ptrdiff_t: long in -64 */
			else
				break;
		}
		if (c == '\0')
			break;
		neg = 0;
		base = 10;
		digits = "0123456789abcdef";
		switch (c) {
		case '%':
			pf_pputc(&pb, '%');
			continue;
		case 'c':
			num[0] = (char)va_arg(ap, int);
			s = num;
			n = 1;
			goto string;
		case 's':
			s = va_arg(ap, char *);
			if (s == NULL)
				s = "(null)";
			for (n = 0; s[n] != '\0' && (prec < 0 || n < prec); n++)
				;
		string:
			if (!left)
				for (i = n; i < width; i++)
					pf_pputc(&pb, ' ');
			for (i = 0; i < n; i++)
				pf_pputc(&pb, s[i]);
			if (left)
				for (i = n; i < width; i++)
					pf_pputc(&pb, ' ');
			continue;
		case 'd':
		case 'i':
			if (lng >= 2)
				v = va_arg(ap, long long);
			else if (lng == 1)
				v = va_arg(ap, long);
			else
				v = va_arg(ap, int);
			if (lng < 0)
				v = (short)v;
			if (v < 0) {
				neg = 1;
				u = (unsigned long long)-v;
			} else
				u = (unsigned long long)v;
			break;
		case 'p':
			u = (unsigned long)va_arg(ap, void *);
			base = 16;
			alt = 1;
			break;
		case 'o':
			base = 8;
			goto unsig;
		case 'X':
			digits = "0123456789ABCDEF";
			/* FALLTHROUGH */
		case 'x':
			base = 16;
			/* FALLTHROUGH */
		case 'u':
		unsig:
			if (lng >= 2)
				u = va_arg(ap, unsigned long long);
			else if (lng == 1)
				u = va_arg(ap, unsigned long);
			else
				u = va_arg(ap, unsigned int);
			if (lng < 0)
				u = (unsigned short)u;
			break;
		default:		/* unknown: print it as is */
			pf_pputc(&pb, '%');
			pf_pputc(&pb, c);
			continue;
		}
		/* number: digits backwards into num */
		n = 0;
		do {
			num[n++] = digits[u % base];
			u /= base;
		} while (u != 0 && n < (int)sizeof(num));
		if (prec >= 0)
			zero = 0;
		i = n;				/* printed length */
		if (prec > n)
			i = prec;
		if (neg || plus || space)
			i++;
		if (alt && base == 16)
			i += 2;
		if (!left && !zero)
			for (; i < width; width--)
				pf_pputc(&pb, ' ');
		if (neg)
			pf_pputc(&pb, '-');
		else if (plus)
			pf_pputc(&pb, '+');
		else if (space)
			pf_pputc(&pb, ' ');
		if (alt && base == 16) {
			pf_pputc(&pb, '0');
			pf_pputc(&pb, digits[10] == 'A' ? 'X' : 'x');
		}
		if (!left && zero)
			for (; i < width; width--)
				pf_pputc(&pb, '0');
		for (; prec > n; prec--)
			pf_pputc(&pb, '0');
		while (n > 0)
			pf_pputc(&pb, num[--n]);
		if (left)
			for (; i < width; width--)
				pf_pputc(&pb, ' ');
	}
	if (pb.size > 0)
		pb.b[pb.len < pb.size ? pb.len : pb.size - 1] = '\0';
	return ((int)pb.len);
}

int
pf_snprintf(char *buf, size_t size, const char *fmt, ...)
{
	va_list ap;
	int n;

	va_start(ap, fmt);
	n = pf_vsnprintf(buf, size, fmt, ap);
	va_end(ap);
	return (n);
}

/*
 * log(9) and addlog(9): OpenBSD builds one line from several calls.  The
 * pieces are gathered here and printed whole at the newline; IRIX
 * printf() sends them to the console and /var/adm/SYSLOG.
 */
static char		pf_logbuf[256];
static size_t		pf_loglen;
static lock_t		pf_loglock;

static void
pf_vlog(const char *fmt, va_list ap)
{
	char tmp[256], *p, *nl;
	size_t k;
	int s, n, i;

	n = pf_vsnprintf(tmp, sizeof(tmp), fmt, ap);
	if (n >= (int)sizeof(tmp))
		n = sizeof(tmp) - 1;
	s = mutex_spinlock(&pf_loglock);
	for (p = tmp; n > 0; ) {
		for (nl = NULL, i = 0; i < n; i++)	/* no memchr in the kernel */
			if (p[i] == '\n') {
				nl = p + i;
				break;
			}
		k = nl != NULL ? (size_t)(nl - p) : (size_t)n;
		if (k > sizeof(pf_logbuf) - 1 - pf_loglen)
			k = sizeof(pf_logbuf) - 1 - pf_loglen;
		bcopy(p, pf_logbuf + pf_loglen, k);
		pf_loglen += k;
		if (nl == NULL)
			break;
		pf_logbuf[pf_loglen] = '\0';
		printf("%s\n", pf_logbuf);
		pf_loglen = 0;
		n -= (int)(nl - p) + 1;
		p = nl + 1;
	}
	mutex_spinunlock(&pf_loglock, s);
}

void
pf_log(int level, char *fmt, ...)
{
	va_list ap;

	va_start(ap, fmt);
	pf_vlog(fmt, ap);
	va_end(ap);
}

void
pf_addlog(const char *fmt, ...)
{
	va_list ap;

	va_start(ap, fmt);
	pf_vlog(fmt, ap);
	va_end(ap);
}

/* ====================================================================== */
/* scheduler hints */

int
pf_irix_should_yield(void)
{
	return (0);		/* PF's purge work is bounded per call */
}

void
pf_irix_yield(void)
{
	/* the IRIX kernel preempts threads at spl0: nothing to do */
}

/* ====================================================================== */
/* identity of the ioctl caller */

uid_t
pf_irix_cur_ruid(void)
{
	cred_t *cr = get_current_cred();

	return (cr != NULL ? cr->cr_ruid : (uid_t)-1);
}

pid_t
pf_irix_cur_pid(void)
{
	return (0);		/* informational (pfctl -vvsr), not kept */
}

/* ====================================================================== */
/* module load and unload */

int
pf_irix_kern_init(void)
{
	spinlock_init(&pf_irix_initlock, "pfinit");
	init_mutex(&pf_irix_rwinit, MUTEX_DEFAULT, "pfrwinit", -1);
	spinlock_init(&pf_loglock, "pflog");
	spinlock_init(&pf_tq_lock, "pftq");
	init_sv(&pf_tq_sv, SV_DEFAULT, "pftq", -1);
	pf_tq_stop = 0;
	pf_tq_running = 1;
	if (sthread_create("pftask", 0, 16384, 0, netthread_pri, KT_PS,
	    (void (*)())pf_tq_main, 0, 0, 0, 0) != 0) {
		pf_tq_running = 0;
		return (ENOMEM);
	}
	pf_irix_up = 1;
	return (0);
}

/*
 * Unload: PF is detached (no hook calls PF any more) and its state
 * freed.  Stop every timeout, then the thread.  Returns EBUSY if the
 * thread does not stop.
 */
int
pf_irix_kern_fini(void)
{
	struct timeout *to;
	toid_t id;
	int s, tries;

	if (!pf_irix_up)
		return (0);
	s = mutex_spinlock(&pf_tq_lock);
	pf_tq_stop = 1;
	mutex_spinunlock(&pf_tq_lock, s);
	for (to = pf_tq_all; to != NULL; to = to->to_allnext) {
		s = mutex_spinlock(&pf_tq_lock);
		to->to_flags &= ~TIMEOUT_PENDING;
		to->to_gen++;
		id = to->to_id;
		to->to_id = 0;
		mutex_spinunlock(&pf_tq_lock, s);
		if (id)
			untimeout_wait(id);	/* waits for a running handler */
	}
	pf_irix_tq_wakeup();
	for (tries = 0; pf_tq_running && tries < 50; tries++)
		delay(HZ / 10);
	if (pf_tq_running)
		return (EBUSY);
	delay(HZ / 10);			/* let the thread leave sthread_exit */
	pf_irix_up = 0;
	return (0);
}

/* for pf_irix.c: locks of PF's own that need a destructor at unload */
void
pf_irix_mtx_destroy(struct mutex *m)
{
	pf_mtx_destroy(m);
}

void
pf_irix_rw_destroy(struct rwlock *rw)
{
	pf_rw_destroy(rw);
}

/* ====================================================================== */
/* pieces of OpenBSD the module does without */

/* ALTQ-style queues (pf "queue" rules): not on IRIX, pfctl is refused */
struct ifq_ops;
struct pfq_ops;
const struct ifq_ops * const ifq_hfsc_ops = NULL;
const struct pfq_ops * const pfq_hfsc_ops = NULL;
const struct ifq_ops * const ifq_fqcodel_ops = NULL;
const struct pfq_ops * const pfq_fqcodel_ops = NULL;

void
hfsc_initialize(void)
{
}

/* bzero that the compiler may not remove (crypto/) */
void
explicit_bzero(void *p, size_t n)
{
	volatile char *vp = p;

	while (n-- > 0)
		*vp++ = 0;
}
