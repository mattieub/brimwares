/*
 * IRIX port of PF: OpenBSD pclock (producer/consumer generation lock).
 * Producers serialise on a spinlock and make the generation odd while
 * they write; consumers retry while it is odd or has changed.
 */
#ifndef _PF_IRIX_SYS_PCLOCK_H_
#define _PF_IRIX_SYS_PCLOCK_H_

#include <sys/mutex.h>

struct pc_lock {
	volatile unsigned int	pcl_gen;
	struct mutex		pcl_mtx;
};
#define PC_LOCK_INITIALIZER()		{ 0, MUTEX_INITIALIZER(IPL_NONE) }

void		pf_pc_lock_init(struct pc_lock *);
unsigned int	pf_pc_sprod_enter(struct pc_lock *);
void		pf_pc_sprod_leave(struct pc_lock *, unsigned int);
void		pf_pc_cons_enter(struct pc_lock *, unsigned int *);
int		pf_pc_cons_leave(struct pc_lock *, unsigned int *);

#define pc_lock_init(p)			pf_pc_lock_init(p)
#define pc_sprod_enter(p)		pf_pc_sprod_enter(p)
#define pc_sprod_leave(p, g)		pf_pc_sprod_leave((p), (g))
#define pc_mprod_enter(p)		pf_pc_sprod_enter(p)
#define pc_mprod_leave(p, g)		pf_pc_sprod_leave((p), (g))
#define pc_cons_enter(p, g)		pf_pc_cons_enter((p), (g))
#define pc_cons_leave(p, g)		pf_pc_cons_leave((p), (g))

#endif
