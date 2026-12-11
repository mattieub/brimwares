#include <stdio.h>
#include <stdbool.h>
int main(void) {
  volatile int z = 0, o = 1; int a = z, b = o; signed char sc = 0; unsigned short us = 0;
  printf("!(bool)0=%d !(bool)1=%d (want 1 0)\n", !((bool)a), !((bool)b));
  printf("(bool)0==0: %d  (bool)1==0: %d (want 1 0)\n", ((bool)a) == 0, ((bool)b) == 0);
  printf("!(int)0=%d !(char)0=%d !(short)0=%d !(unsigned)0=%d (want 1 1 1 1)\n", !((int)a), !((char)a), !((short)a), !((unsigned)a));
  printf("!(bool)sc=%d !(bool)us=%d (want 1 1)\n", !((bool)sc), !((bool)us));
  printf("ternary: %d (want 7)\n", !((bool)a) ? 7 : 9);
  { bool x = (bool)a; printf("!bool_var=%d (want 1)\n", !x); }
  printf("!!(bool)1=%d !(bool)(a+0)=%d (want 1 1)\n", !!((bool)b), !((bool)(a+0)));
  printf("(bool)!a=%d (want 1)\n", (int)(bool)!a);
  return 0; }
