#include <stdio.h>
#include <sys/syssgi.h>
#include <time.h>
int main(void){ struct timespec r, t; long s = syssgi(SGI_CYCLECNTR_SIZE);
clock_getres(CLOCK_SGI_CYCLE,&r); clock_gettime(CLOCK_SGI_CYCLE,&t);
printf("cyclecntr bits=%ld res=%ld ns now=%ld s\n", s, r.tv_nsec, (long)t.tv_sec); return 0;}
