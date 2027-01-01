/*
 * IRIX port of PF: shadow of <sys/param.h>.  Includes the system header,
 * then, when building the kernel module, the compatibility layer, which
 * every PF file needs and MIPSpro cannot force-include (-include is
 * ignored without a diagnostic).
 */
#include "/usr/include/sys/param.h"
#if defined(_KERNEL) && defined(PF_IRIX)
#include <pf_compat.h>
#endif
