/* IRIX port of PF: OpenBSD refcnt(9) on IRIX atomic operations. */
#ifndef _PF_IRIX_SYS_REFCNT_H_
#define _PF_IRIX_SYS_REFCNT_H_

#include <sys/types.h>
#include <sys/atomic_ops.h>

struct refcnt {
	volatile unsigned int	r_refs;
	int			r_traceidx;
};
#define REFCNT_INITIALIZER()		{ 1, 0 }

#define refcnt_init(r)			((r)->r_refs = 1, (r)->r_traceidx = 0)
#define refcnt_init_trace(r, i)		refcnt_init(r)
#define refcnt_take(r)			((void)atomicAddUint(&(r)->r_refs, 1))
/* 1 when the last reference is dropped, as in OpenBSD */
#define refcnt_rele(r)			(atomicAddUint(&(r)->r_refs, (unsigned)-1) == 0)
#define refcnt_read(r)			((r)->r_refs)
#define refcnt_shared(r)		((r)->r_refs > 1)

#endif
