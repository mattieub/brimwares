/*
 * IRIX port of PF: OpenBSD rwlock(9) on IRIX mrlocks (sleeping
 * reader/writer locks).  The step-2 prototype found every hook called at
 * spl0 on a kernel stack, from interrupt threads, system threads or
 * processes, where IRIX allows blocking on a mutex or an mrlock.
 *
 * An mrlock needs run-time initialisation: RWLOCK_INITIALIZER leaves
 * rwl_init at 0 and the first use initialises the lock.  rw_status()
 * needs the writer: it is kept in rwl_owner.
 * <sys/sema.h> defines Solaris-like rw_* macros: they are undefined here.
 */
#ifndef _PF_IRIX_SYS_RWLOCK_H_
#define _PF_IRIX_SYS_RWLOCK_H_

#include <sys/types.h>
#include <sys/sema.h>

#undef rw_init
#undef rw_enter
#undef rw_exit
#undef rw_tryupgrade
#undef rw_downgrade
#undef rw_destroy
#undef RW_WRITE_HELD
#undef RW_READ_HELD

struct rwlock {
	mrlock_t	 rwl_mr;
	const char	*rwl_name;
	volatile int	 rwl_init;	/* 0 until the mrlock is initialised */
	void		*volatile rwl_owner; /* writer (curthreadp) */
	volatile int	 rwl_readers;
};

#define RWLOCK_INITIALIZER(name)	{ { 0 }, (name), 0, NULL, 0 }

/* rw_enter() flags and rw_status() results, as in OpenBSD. */
#define RW_WRITE		0x0001UL
#define RW_READ			0x0002UL
#define RW_DOWNGRADE		0x0004UL
#define RW_OPMASK		0x0007UL
#define RW_INTR			0x0010UL
#define RW_SLEEPFAIL		0x0020UL
#define RW_NOSLEEP		0x0040UL
#define RW_RECURSEFAIL		0x0080UL
#define RW_DUPOK		0x0100UL
#define RW_WRITE_OTHER		0x0100UL	/* rw_status() only */

void	pf_rw_init(struct rwlock *, const char *);
void	pf_rw_enter_read(struct rwlock *);
void	pf_rw_enter_write(struct rwlock *);
void	pf_rw_exit_read(struct rwlock *);
void	pf_rw_exit_write(struct rwlock *);
void	pf_rw_exit(struct rwlock *);
int	pf_rw_enter(struct rwlock *, int);
int	pf_rw_status(struct rwlock *);

#define rw_init(rw, name)		pf_rw_init((rw), (name))
#define rw_init_flags(rw, name, f)	pf_rw_init((rw), (name))
#define rw_enter_read(rw)		pf_rw_enter_read(rw)
#define rw_enter_write(rw)		pf_rw_enter_write(rw)
#define rw_exit_read(rw)		pf_rw_exit_read(rw)
#define rw_exit_write(rw)		pf_rw_exit_write(rw)
#define rw_exit(rw)			pf_rw_exit(rw)
#define rw_enter(rw, f)			pf_rw_enter((rw), (int)(f))
#define rw_status(rw)			pf_rw_status(rw)
#define rw_assert_wrlock(rw)		KASSERT(pf_rw_status(rw) == RW_WRITE)
#define rw_assert_rdlock(rw)		KASSERT(pf_rw_status(rw) == RW_READ)
#define rw_assert_anylock(rw)		KASSERT(pf_rw_status(rw) != 0)
#define rw_assert_unlocked(rw)		KASSERT(pf_rw_status(rw) != RW_WRITE)

#endif
