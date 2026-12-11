#include <stdio.h>
enum t { A=1,B,C,D,E,F,G,H,I,J,K,L,M, N };
const enum t tab[][N] = {
 [0] = { A, B },
 [1] = { A, B, C, D, E, F, G, H, I, J, K, L },
 [3] = { A, C },
 [9] = { A, B, C },
 [17] = { A, B, C, D, E, F, G, H, I, J, K, L, M },
 [19] = { A, D, E, F },
};
int main(void){ int i,j; printf("n=%d\n",(int)(sizeof tab/sizeof tab[0]));
 for(i=0;i<20;i++){ if(!tab[i][0]) continue; printf("%2d:",i); for(j=0;j<N;j++) printf(" %d",tab[i][j]); printf("\n");} return 0;}
