/*
 * printf-z.c: what the IRIX libc printf family does with the C99 length
 * modifiers. Only snprintf is used: printf and fprintf write without end
 * with z, t or j (run the program with a file size limit anyway).
 *
 *   cc -n32 -o printf-z printf-z.c && (ulimit -f 100; ./printf-z)
 *
 * IRIX 6.5.30: z, t and j fill the whole buffer with spaces (r = 47 for a
 * 48-byte buffer); hh, h, ll and L are right.
 */
#include <stdio.h>
#include <stddef.h>
#include <sys/types.h>
#include <inttypes.h>

#define T(f, v) do { char b[48]; int r = snprintf(b, sizeof b, "<" f ">", v); \
	printf("%-5s r=%2d %s\n", f, r, r > 20 ? "(spaces: not supported)" : b); \
	} while (0)

int
main(void)
{
	T("%zu", (size_t)4);
	T("%zd", (ssize_t)-4);
	T("%td", (ptrdiff_t)-5);
	T("%jd", (intmax_t)-6);
	T("%ju", (uintmax_t)6);
	T("%hhu", (unsigned char)7);
	T("%hd", (short)-9);
	T("%lld", -8LL);
	T("%Lf", (long double)1.5);
	return 0;
}
