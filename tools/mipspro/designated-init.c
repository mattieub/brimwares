#include <stdio.h>
struct s { int a; int b; };
const int one[] = { [0]=1, [3]=3, [9]=9, [17]=17, [19]=19 };
const struct s st[] = { [0]={1,1}, [3]={3,3}, [9]={.b=9}, [17]={17,17}, [19]={.a=19} };
const int two[][3] = { [0]={1}, [3]={3,3}, [9]={9,9,9}, [17]={17}, [19]={19} };
const int twoscal[][3] = { [0]={1}, [3]={3}, [9]={9}, [17]={17}, [19]={19} };
int main(void){ int i;
 printf("one n=%d:",(int)(sizeof one/sizeof one[0])); for(i=0;i<20;i++) if(one[i]) printf(" %d@%d",one[i],i); printf("\n");
 printf("st  n=%d:",(int)(sizeof st/sizeof st[0])); for(i=0;i<20;i++) if(st[i].a||st[i].b) printf(" %d,%d@%d",st[i].a,st[i].b,i); printf("\n");
 printf("two n=%d:",(int)(sizeof two/sizeof two[0])); for(i=0;i<20;i++) if(two[i][0]) printf(" %d,%d,%d@%d",two[i][0],two[i][1],two[i][2],i); printf("\n");
 printf("tws n=%d:",(int)(sizeof twoscal/sizeof twoscal[0])); for(i=0;i<20;i++) if(twoscal[i][0]) printf(" %d@%d",twoscal[i][0],i); printf("\n");
 return 0;}
