/*
 * IRIX port of PF, user side: OpenBSD <sys/cdefs.h>, <sys/types.h> and
 * libc pieces for pfctl (MIPSpro c99, -64).  Same type spellings as the
 * kernel side (irix/include/pf_compat.h).
 */
#ifndef _PF_COMPAT_USER_H_
#define _PF_COMPAT_USER_H_

#include <sys/types.h>
#include <sys/endian.h>
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>

#ifndef _PF_U_INT64_T
#define _PF_U_INT64_T
typedef __uint64_t	u_int64_t;
#endif
#ifndef __P
#define __P(args)	args
#endif
#define RTLABEL_LEN	32

/* cdefs.h */
#ifndef __attribute__
#define __attribute__(x)
#endif
#define __packed
#define __aligned(x)
#define __unused
#define __used
#define __dead
#define __predict_true(e)	(e)
#define __predict_false(e)	(e)
#define __BEGIN_DECLS
#define __END_DECLS
#ifndef __CONCAT
#define __CONCAT(x, y)		x ## y
#endif
#ifndef __STRING
#define __STRING(x)		#x
#endif
#define __bounded(x)
#define __nonnull(x)
#define __DECONST(t, p)		((t)(__psunsigned_t)(const void *)(p))
#define __UNCONST(p)		((void *)(__psunsigned_t)(const void *)(p))
/* OpenBSD libc internals (lib/libc/*) */
#define DEF_WEAK(x)
#define DEF_STRONG(x)
#define PROTO_NORMAL(x)
#define PROTO_DEPRECATED(x)
#define __warn_references(s, m)
#define __weak_alias(a, b)

/* sys/param.h */
#ifndef nitems
#define nitems(a)		(sizeof(a) / sizeof((a)[0]))
#endif
#ifndef MIN
#define MIN(a, b)		(((a) < (b)) ? (a) : (b))
#endif
#ifndef MAX
#define MAX(a, b)		(((a) > (b)) ? (a) : (b))
#endif
#define SET(t, f)		((t) |= (f))
#define CLR(t, f)		((t) &= ~(f))
#define ISSET(t, f)		((t) & (f))
#define READ_ONCE(x)		(x)

/* byte order (big-endian host) */
#define swap16(x)	((u_int16_t)((((x) & 0xffU) << 8) | (((x) >> 8) & 0xffU)))
#define swap32(x)	((u_int32_t)((((x) & 0xffU) << 24) | (((x) & 0xff00U) << 8) | \
			    (((x) >> 8) & 0xff00U) | (((x) >> 24) & 0xffU)))
#define swap64(x)	((u_int64_t)swap32((u_int32_t)(x)) << 32 | \
			    swap32((u_int32_t)((u_int64_t)(x) >> 32)))
#define htole32(x)	swap32(x)
#define htole64(x)	swap64(x)
#define letoh32(x)	swap32(x)
#define letoh64(x)	swap64(x)
#define htobe64(x)	((u_int64_t)(x))
#define be64toh(x)	((u_int64_t)(x))
#define betoh64(x)	((u_int64_t)(x))

#include "../../include/pf_ioccom.h"	/* OpenBSD DIOC* encoding */

/* libc (irix/pfctl/compat.c and OpenBSD's lib/libc) */
extern char	*__progname;
int	 asprintf(char **, const char *, ...);
int	 vasprintf(char **, const char *, va_list);
u_int32_t arc4random(void);
void	 arc4random_buf(void *, size_t);
u_int32_t arc4random_uniform(u_int32_t);
long long strtonum(const char *, long long, long long, const char **);
void	*reallocarray(void *, size_t, size_t);
char	*strndup(const char *, size_t);
size_t	 strnlen(const char *, size_t);
char	*strsep(char **, const char *);
int	 inet_net_pton(int, const char *, void *, size_t);
void	 explicit_bzero(void *, size_t);
void	 freezero(void *, size_t);
int	 uid_from_user(const char *, uid_t *);
int	 gid_from_group(const char *, gid_t *);
struct protoent;
struct protoent *pf_irix_getprotobyname(const char *);

#endif /* _PF_COMPAT_USER_H_ */
