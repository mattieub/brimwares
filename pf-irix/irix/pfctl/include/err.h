/* IRIX port of PF, user side: OpenBSD <err.h> (lib/libc/gen/*err*.c) */
#ifndef _PF_IRIX_ERR_H_
#define _PF_IRIX_ERR_H_
#include <stdarg.h>
void	err(int, const char *, ...);
void	verr(int, const char *, va_list);
void	errx(int, const char *, ...);
void	verrx(int, const char *, va_list);
void	warn(const char *, ...);
void	vwarn(const char *, va_list);
void	warnx(const char *, ...);
void	vwarnx(const char *, va_list);
#endif
