/* MIPSpro bug 4: a structure passed by value from *pointer in a static
   function, when the argument is split between registers and the stack
   (n32: 8 argument registers of 8 bytes; here 1 + 4 + 3 in registers
   and the last 8 bytes of "second" on the stack), is wrong at -O2: its
   part on the stack is garbage. Right at -O1 and -O0. */
#include <stdio.h>
typedef struct { char const *file; int line; int column; int byte; } boundary;
typedef struct { boundary start; boundary end; } location;
void show (char const *d, location first, location second);
location saved;

static void
pass (location const *loc)
{
  show ("second", saved, *loc);
}

void
show (char const *d, location first, location second)
{
  printf ("%s: %d.%d@%d-%d.%d@%d (want 14.1@0-15.6@5)\n", d,
          second.start.line, second.start.column, second.start.byte,
          second.end.line, second.end.column, second.end.byte);
}

int
main (void)
{
  static char const f[] = "input.y";
  location b = {{f, 14, 1, 0}, {f, 15, 6, 5}};
  saved = b;
  pass (&b);
  show ("direct", saved, b);
  return 0;
}
