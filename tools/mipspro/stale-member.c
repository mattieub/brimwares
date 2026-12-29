/* MIPSpro bug 7: an automatic structure whose member is tested against a
   constant by the first operand of &&, a call in the body of the if that
   stores a new value into the structure through its address, and the
   member tested again after the if: at -O2 that test decides on the
   value that the first test gave (0 here), not on the one stored.  Right
   at -O1 and -O0, with a global structure or one reached through a
   pointer parameter, when the first test is not the first operand of &&
   or gives no value (!= 1, == a variable), and when the member is used
   for more than the branch (return t.cls).  The shape of the parsers of
   libksba 1.9.2 (cms-parser.c: a signed message with its content lost
   its certificates). */
#include <stdio.h>

struct tag { int cls; int cons; unsigned long tag; };
static int n;

/* the first call gives cls 0 (an end tag), the next ones cls 2 */
int
read_tag (struct tag *t)
{
  t->cls = n ? 2 : 0;
  t->cons = n ? 1 : 0;
  t->tag = 0;
  n++;
  return 0;
}

/* 1 if the tag after an optional end tag has class 2 */
int
context_follows (void)
{
  struct tag t;

  if (read_tag (&t))
    return -1;
  if (t.cls == 0 && !t.tag && !t.cons)
    {                           /* an end tag: skip it */
      if (read_tag (&t))
        return -1;
    }
  if (t.cls == 2)
    return 1;
  return 0;
}

int
main (void)
{
  int c = context_follows ();

  printf ("context_follows: %d (want 1), %s\n", c, c == 1 ? "right" : "WRONG");
  return 0;
}
