/*
 * IRIX port of PF, user side: IRIX <sys/types.h>, then the OpenBSD
 * spellings every pfctl and libc file expects from it (u_int64_t,
 * cdefs macros): MIPSpro ignores -include, so they come from here.
 */
#ifndef _PF_IRIX_USER_SYS_TYPES_H_
#define _PF_IRIX_USER_SYS_TYPES_H_
#include "/usr/include/sys/types.h"
#include <pf_compat_user.h>
#endif
