/* IRIX port of PF: limits used by pfvar.h. */
#include <sys/param.h>
#ifndef PATH_MAX
#define PATH_MAX	MAXPATHLEN
#endif
