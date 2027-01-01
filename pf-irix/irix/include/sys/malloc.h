/*
 * IRIX port of PF: OpenBSD malloc(9).  The IRIX kernel has a malloc of
 * its own with another signature: PF's calls are renamed.  free() takes
 * the size, which kmem_free() needs; OpenBSD callers that pass 0 are
 * handled by a size header (see pf_irix_kern.c).
 */
#ifndef _PF_IRIX_SYS_MALLOC_H_
#define _PF_IRIX_SYS_MALLOC_H_

#include <sys/types.h>
#ifdef _KERNEL
#include <sys/stream.h>	/* first: its malloc/free macros are replaced below */
#endif

/* types: only recorded */
#define M_DEVBUF	2
#define M_TEMP		127
#define M_PF		118
#define M_RTABLE	5
#define M_IFADDR	9
#define M_IFGROUP	133

/* flags */
#define M_WAITOK	0x0001
#define M_NOWAIT	0x0002
#define M_CANFAIL	0x0004
#define M_ZERO		0x0008

void	*pf_malloc(size_t, int, int);
void	*pf_mallocarray(size_t, size_t, int, int);
void	 pf_free(void *, int, size_t);

/* IRIX sys/stream.h has malloc/free macros of its own (STREAMS) */
#undef malloc
#undef free
#define malloc(sz, type, fl)		pf_malloc((sz), (type), (fl))
#define mallocarray(n, sz, type, fl)	pf_mallocarray((n), (sz), (type), (fl))
#define free(p, type, sz)		pf_free((p), (type), (sz))

#endif
