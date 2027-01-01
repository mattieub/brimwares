/*
 * IRIX port of PF: OpenBSD timeout(9) and task(9).
 *
 * The work of both runs in one kernel thread of the module ("pftask",
 * sthread_create), where sleeping locks may be taken: an IRIX itimeout()
 * handler only queues the timeout for that thread and wakes it, whatever
 * context IRIX calls it in.
 */
#ifndef _PF_IRIX_SYS_TIMEOUT_H_
#define _PF_IRIX_SYS_TIMEOUT_H_

#include <sys/types.h>
#include <sys/queue.h>

struct timeout {
	TAILQ_ENTRY(timeout)	 to_list;	/* queued for pftask */
	struct timeout		*to_allnext;	/* every timeout used: unload */
	void			(*to_func)(void *);
	void			*to_arg;
	int			 to_id;		/* IRIX toid_t, 0 if none */
	volatile int		 to_flags;
	unsigned int		 to_gen;	/* a stale itimeout() firing is ignored */
};
#define TIMEOUT_PENDING		0x01	/* itimeout() armed */
#define TIMEOUT_QUEUED		0x02	/* waiting for pftask */
#define TIMEOUT_PROC		0x04	/* flags accepted for compatibility */
#define TIMEOUT_MPSAFE		0x08
#define TIMEOUT_KNOWN		0x10	/* on the to_allnext list */

#define TIMEOUT_INITIALIZER(f, a)	{ { NULL, NULL }, NULL, (f), (a), 0, 0, 0 }
#define TIMEOUT_INITIALIZER_FLAGS(f, a, k, fl) TIMEOUT_INITIALIZER(f, a)

void	pf_timeout_set(struct timeout *, void (*)(void *), void *);
int	pf_timeout_add(struct timeout *, int);		/* ticks */
int	pf_timeout_add_sec(struct timeout *, int);
int	pf_timeout_add_msec(struct timeout *, int);
int	pf_timeout_del(struct timeout *);
int	pf_timeout_pending(struct timeout *);

#define timeout_set(to, f, a)		pf_timeout_set((to), (f), (a))
#define timeout_set_proc(to, f, a)	pf_timeout_set((to), (f), (a))
#define timeout_add(to, t)		pf_timeout_add((to), (t))
#define timeout_add_sec(to, s)		pf_timeout_add_sec((to), (s))
#define timeout_add_msec(to, ms)	pf_timeout_add_msec((to), (ms))
#define timeout_del(to)			pf_timeout_del(to)
#define timeout_del_barrier(to)		pf_timeout_del(to)
#define timeout_pending(to)		pf_timeout_pending(to)
#define timeout_initialized(to)		((to)->to_func != NULL)

struct task {
	TAILQ_ENTRY(task)	 t_entry;
	void			(*t_func)(void *);
	void			*t_arg;
	volatile int		 t_flags;
};
#define TASK_ONQUEUE		0x01
#define TASK_INITIALIZER(f, a)		{ { NULL, NULL }, (f), (a), 0 }

struct taskq;
extern struct taskq *const systq, *const systqmp, *const net_tq_pf;

void	pf_task_set(struct task *, void (*)(void *), void *);
int	pf_task_add(struct taskq *, struct task *);
int	pf_task_del(struct taskq *, struct task *);

#define task_set(t, f, a)		pf_task_set((t), (f), (a))
#define task_add(tq, t)			pf_task_add((tq), (t))
#define task_del(tq, t)			pf_task_del((tq), (t))
#define task_pending(t)			((t)->t_flags & TASK_ONQUEUE)
#define net_tq(i)			net_tq_pf

#endif
