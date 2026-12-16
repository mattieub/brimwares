/* MIPSpro bug 5: an automatic array of char (or a char array member of
   an automatic structure) initialized by a string literal that begins
   with a NUL is all zeros, at every optimization level. Its size is
   right. Static arrays, string literals used directly, and strings whose
   NUL is not the first character are right. */
#include <stdio.h>

struct st { char a[4]; int x; };
static const char sarr[] = "\0abc";

static void
show (const char *t, const char *m, int n, const char *want)
{
  printf ("%-16s", t);
  for (int i = 0; i < n; i++)
    printf (" %02x", (unsigned char) m[i]);
  printf ("  (want %s)\n", want);
}

int
main (void)
{
  const char hex[] = "\x00\x01\x02\x03";
  unsigned char u[] = "\0abc";
  struct st s = { "\0xy", 1 };
  const char mid[] = "a\0bc";
  show ("auto \"\\x00...\"", hex, 4, "00 01 02 03");
  show ("auto unsigned", (const char *) u, 4, "00 61 62 63");
  show ("auto struct", s.a, 4, "00 78 79 00");
  show ("NUL not first", mid, 4, "61 00 62 63");
  show ("static", sarr, 4, "00 61 62 63");
  show ("literal", "\0abc", 4, "00 61 62 63");
  return 0;
}
