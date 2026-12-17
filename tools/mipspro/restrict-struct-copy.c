/* MIPSpro 7.4.4m bug 6: a structure assignment through a restrict
 * pointer, the last store of the function, is dropped at -O2 when the
 * structure comes from function results. Reduced from png_handle_cHRM
 * of libpng 1.6.59 (pngrutil.c). Build: c99 -n32 -O2 restrict-struct-copy.c
 */
#include <stdio.h>

typedef struct { int a, b, c, d, e, f, g, h; } eight;
struct st { int pad; eight m; };

/* outside the view of the optimizer, as a function in another file */
int (*volatile valp) (int);
static int val0 (int i) { return i; }
static int val (int i) { return valp (i); }

/* wrong at -O2: p->m stays as it was */
void last_copy (struct st * restrict p)
{
	eight x;
	x.a = val (1); x.b = val (2); x.c = val (3); x.d = val (4);
	x.e = val (5); x.f = val (6); x.g = val (7); x.h = val (8);
	p->m = x;
}

/* right: another store through p follows the copy */
void copy_then_store (struct st * restrict p)
{
	eight x;
	x.a = val (1); x.b = val (2); x.c = val (3); x.d = val (4);
	x.e = val (5); x.f = val (6); x.g = val (7); x.h = val (8);
	p->m = x;
	p->pad = val (9);
}

/* right: the same without restrict */
void no_restrict (struct st *p)
{
	eight x;
	x.a = val (1); x.b = val (2); x.c = val (3); x.d = val (4);
	x.e = val (5); x.f = val (6); x.g = val (7); x.h = val (8);
	p->m = x;
}

static void show (char const *what, void (*f) (struct st *))
{
	struct st s = { 0 };
	f (&s);
	printf ("%-16s m = %d %d ... %d  (want 1 2 ... 8)\n", what,
		s.m.a, s.m.b, s.m.h);
}

int main (void)
{
	valp = val0;
	show ("last_copy", last_copy);
	show ("copy_then_store", copy_then_store);
	show ("no_restrict", no_restrict);
	return 0;
}
