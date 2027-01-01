/*
 * IRIX port of PF, user side: the two OpenBSD sysctls pfctl reads
 * (pfctl_init_options), answered by compat.c.
 */
#ifndef _PF_IRIX_SYSCTL_H_
#define _PF_IRIX_SYSCTL_H_
#define CTL_KERN		1
#define KERN_MAXCLUSTERS	67	/* = NMBCLUSTERS of the module */
#define CTL_HW			6
#define HW_PHYSMEM64		19
#define CTL_NET			4
#define NET_RT_TABLE		5
int	pf_irix_sysctl(const int *, u_int, void *, size_t *, void *, size_t);
#define sysctl	pf_irix_sysctl
#endif
