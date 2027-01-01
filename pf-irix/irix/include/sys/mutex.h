/*
 * IRIX port of PF: OpenBSD mutex(9) on IRIX spinlocks.
 *
 * mtx_enter() raises the spl (mutex_spinlock); nothing may sleep inside.
 * On an MP kernel a lock_t must go through spinlock_init(): static mutexes
 * (MUTEX_INITIALIZER) are initialised on first use, under a lock of the
 * layer set up at module load.
 */
#ifndef _PF_IRIX_SYS_MUTEX_H_
#define _PF_IRIX_SYS_MUTEX_H_

#include <sys/types.h>
#include <sys/sema.h>

/*
 * IRIX has a struct mutex of its own (sema.h, behind mutex_t): the OpenBSD
 * one is renamed; IRIX code past this point only uses the mutex_t typedef.
 */
#define mutex		pf_obsd_mutex

struct mutex {
	lock_t		 mtx_lock;
	int		 mtx_s;		/* spl saved by the holder */
	int		 mtx_ipl;
	void		*mtx_owner;
	volatile int	 mtx_inited;	/* spinlock_init() done (lazily) */
};

#define MUTEX_INITIALIZER(ipl)		{ 0, 0, (ipl), NULL, 0 }
#define MUTEX_INITIALIZER_FLAGS(ipl, name, flags) MUTEX_INITIALIZER(ipl)

void	pf_mtx_init(struct mutex *, int);
void	pf_mtx_enter(struct mutex *);
int	pf_mtx_enter_try(struct mutex *);
void	pf_mtx_leave(struct mutex *);
int	pf_mtx_owned(struct mutex *);

#define mtx_init(m, ipl)		pf_mtx_init((m), (ipl))
#define mtx_init_flags(m, ipl, n, f)	pf_mtx_init((m), (ipl))
#define mtx_enter(m)			pf_mtx_enter(m)
#define mtx_enter_try(m)		pf_mtx_enter_try(m)
#define mtx_leave(m)			pf_mtx_leave(m)
#define mtx_owned(m)			pf_mtx_owned(m)
#define MUTEX_ASSERT_LOCKED(m)		KASSERT(pf_mtx_owned(m))
#define MUTEX_ASSERT_UNLOCKED(m)	KASSERT(!pf_mtx_owned(m))

#endif
