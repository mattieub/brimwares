/* IRIX port of PF, user side: struct refcnt as the module has it */
#ifndef _PF_IRIX_REFCNT_H_
#define _PF_IRIX_REFCNT_H_
struct refcnt {
	volatile unsigned int	r_refs;
	int			r_traceidx;
};
#define refcnt_init(r)	((r)->r_refs = 1, (r)->r_traceidx = 0)
#endif
