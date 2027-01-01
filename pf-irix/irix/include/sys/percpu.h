/*
 * IRIX port of PF: OpenBSD percpu(9) counters, kept as one shared array
 * updated with atomic operations (the Octane tested has one CPU; this stays correct
 * on more).
 */
#ifndef _PF_IRIX_SYS_PERCPU_H_
#define _PF_IRIX_SYS_PERCPU_H_

#include <sys/types.h>

struct cpumem;		/* the memory itself: no CPU-private copies */

struct cpumem	*pf_cpumem_malloc(size_t, int);
void		 pf_cpumem_free(struct cpumem *, int, size_t);
#define cpumem_malloc(sz, type)		pf_cpumem_malloc((sz), (type))
#define cpumem_free(cm, type, sz)	pf_cpumem_free((cm), (type), (sz))
#define cpumem_enter(cm)		((void *)(cm))
#define cpumem_leave(cm, p)		((void)(p))

struct cpumem_iter { int cpu; };
#define cpumem_first(i, cm)		((i)->cpu = 0, (void *)(cm))
#define cpumem_next(i, cm)		((void *)NULL)
#define CPUMEM_FOREACH(var, iter, cm)					\
	for ((var) = cpumem_first((iter), (cm)); (var) != NULL;		\
	    (var) = cpumem_next((iter), (cm)))

/* counters: an array of uint64_t, one per counter */
struct cpumem	*pf_counters_alloc(unsigned int);
void		 pf_counters_free(struct cpumem *, unsigned int);
void		 pf_counters_read(struct cpumem *, uint64_t *, unsigned int,
		    uint64_t *);
void		 pf_counters_zero(struct cpumem *, unsigned int);
void		 pf_counters_add(struct cpumem *, unsigned int, uint64_t);
#define counters_alloc(n)		pf_counters_alloc(n)
#define counters_free(c, n)		pf_counters_free((c), (n))
#define counters_read(c, o, n, s)	pf_counters_read((c), (o), (n), (s))
#define counters_zero(c, n)		pf_counters_zero((c), (n))
#define counters_inc(c, i)		pf_counters_add((c), (i), 1)
#define counters_add(c, i, v)		pf_counters_add((c), (i), (v))
#define counters_dec(c, i)		pf_counters_add((c), (i), (uint64_t)-1)
#define counters_pkt(c, p, b, v)	(pf_counters_add((c), (p), 1),	\
					 pf_counters_add((c), (b), (v)))

#endif
