// Region Digits board maker. Every board is solved by named deductions only, never by trying.
// usage: gen W H GRADE COUNT SEED  ->  lines: W H grade steps regions givens solution
// grade 1: singles; 2: + "every place left for D touches this square"; 3: + pairs inside a region.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#define MX 64
static int W,H,N; static uint64_t rs;
static uint32_t rnd(uint32_t n){rs^=rs<<13;rs^=rs>>7;rs^=rs<<17;return (uint32_t)((rs>>16)%n);}
static int nb[MX][8],nn[MX]; static uint64_t touch[MX];
static int reg[MX],nr,rsz[MX]; static uint64_t rmask[MX];
static void setup(void){for(int i=0;i<N;i++){nn[i]=0;touch[i]=0;for(int dy=-1;dy<2;dy++)for(int dx=-1;dx<2;dx++){int x=i%W+dx,y=i/W+dy;if((dx||dy)&&x>=0&&y>=0&&x<W&&y<H){nb[i][nn[i]++]=y*W+x;touch[i]|=1ull<<(y*W+x);}}}}
static int cut(void){ // grow regions from random seeds
  for(int i=0;i<N;i++)reg[i]=-1; nr=0;
  for(;;){int best=-1,bf=9,c=0; // start where there is least room
    for(int i=0;i<N;i++)if(reg[i]<0){int f=0;int x=i%W,y=i/W;if(x&&reg[i-1]<0)f++;if(x<W-1&&reg[i+1]<0)f++;if(y&&reg[i-W]<0)f++;if(y<H-1&&reg[i+W]<0)f++;
      if(f<bf){bf=f;best=i;c=1;}else if(f==bf&&rnd(++c)==0)best=i;}
    if(best<0)break;
    int want=rnd(10);want=want<6?5:want<8?4:want<9?3:2;
    int cells[5],n=1;cells[0]=best;reg[best]=nr;
    while(n<want){int cand[20],k=0;for(int j=0;j<n;j++){int i=cells[j],x=i%W,y=i/W;if(x&&reg[i-1]<0)cand[k++]=i-1;if(x<W-1&&reg[i+1]<0)cand[k++]=i+1;if(y&&reg[i-W]<0)cand[k++]=i-W;if(y<H-1&&reg[i+W]<0)cand[k++]=i+W;}
      if(!k)break;int p=cand[rnd(k)];reg[p]=nr;cells[n++]=p;}
    rsz[nr]=n;nr++;}
  int ones=0;memset(rmask,0,sizeof rmask);for(int i=0;i<N;i++)rmask[reg[i]]|=1ull<<i;for(int r=0;r<nr;r++)ones+=rsz[r]==1;
  return ones<=1;}
static int sol[MX]; static long budget;
static int fill(uint8_t*cand){ if(--budget<0)return 0;
  int b=-1,bc=9;for(int i=0;i<N;i++)if(!sol[i]){int c=__builtin_popcount(cand[i]);if(c<bc){bc=c;b=i;}}
  if(b<0)return 1;if(!bc)return 0;
  int o[5],k=0;for(int d=0;d<5;d++)if(cand[b]>>d&1)o[k++]=d;for(int i=k-1;i>0;i--){int j=rnd(i+1),t=o[i];o[i]=o[j];o[j]=t;}
  for(int q=0;q<k;q++){uint8_t c2[MX];memcpy(c2,cand,N);int d=o[q];sol[b]=d+1;uint64_t m=touch[b]|rmask[reg[b]];for(int i=0;i<N;i++)if(m>>i&1)c2[i]&=~(1<<d);
    c2[b]=1<<d;if(fill(c2))return 1;sol[b]=0;}
  return 0;}
static int steps,used;
static int place(int*v,uint8_t*c,int i,int d){v[i]=d+1;c[i]=0;uint64_t m=touch[i]|rmask[reg[i]];for(int j=0;j<N;j++)if(m>>j&1)c[j]&=~(1<<d);return 1;}
static int logic(const int*g,int max){int v[MX];uint8_t c[MX];for(int i=0;i<N;i++){v[i]=0;c[i]=(1<<rsz[reg[i]])-1;}
  int left=N;for(int i=0;i<N;i++)if(g[i]){place(v,c,i,g[i]-1);left--;}
  used=1;steps=0;
  while(left){int did=0;
    for(int i=0;i<N&&!did;i++)if(!v[i]){if(!c[i])return 0;if(__builtin_popcount(c[i])==1){place(v,c,i,__builtin_ctz(c[i]));did=1;}}
    for(int r=0;r<nr&&!did;r++)for(int d=0;d<rsz[r]&&!did;d++){int k=0,w=-1,has=0;for(int i=0;i<N;i++)if(reg[i]==r){if(v[i]==d+1)has=1;if(!v[i]&&(c[i]>>d&1)){k++;w=i;}}
      if(has)continue;if(!k)return 0;if(k==1){place(v,c,w,d);did=1;}}
    if(did){left--;steps++;continue;}
    if(max>=2){for(int r=0;r<nr&&!did;r++)for(int d=0;d<rsz[r]&&!did;d++){uint64_t p=0;for(int i=0;i<N;i++)if(reg[i]==r&&!v[i]&&(c[i]>>d&1))p|=1ull<<i;
        if(!p)continue;for(int i=0;i<N;i++)if(!v[i]&&reg[i]!=r&&(c[i]>>d&1)&&(p&~touch[i])==0){c[i]&=~(1<<d);did=1;}}
      if(did){if(used<2)used=2;steps+=3;continue;}}
    if(max>=3){for(int a=0;a<N&&!did;a++)if(!v[a]&&__builtin_popcount(c[a])==2)for(int b=a+1;b<N&&!did;b++)if(!v[b]&&reg[b]==reg[a]&&c[b]==c[a]){
        uint64_t m=(touch[a]|rmask[reg[a]])&(touch[b]|rmask[reg[b]])&~(1ull<<a|1ull<<b);
        for(int i=0;i<N;i++)if((m>>i&1)&&!v[i]&&(c[i]&c[a])){c[i]&=~c[a];did=1;}}
      if(did){used=3;steps+=6;continue;}}
    return 0;}
  for(int i=0;i<N;i++)if(v[i]!=sol[i])return 0;
  return used;}
int main(int ac,char**av){W=atoi(av[1]);H=atoi(av[2]);N=W*H;int G=atoi(av[3]),cnt=atoi(av[4]);rs=strtoull(av[5],0,10)*0x9E3779B97F4A7C15ull|1;for(int i=0;i<20;i++)rnd(2);setup();
  while(cnt){if(!cut())continue;memset(sol,0,sizeof sol);uint8_t c[MX];for(int i=0;i<N;i++)c[i]=(1<<rsz[reg[i]])-1;budget=3000;if(!fill(c))continue;
    int g[MX];memcpy(g,sol,sizeof g);int o[MX];for(int i=0;i<N;i++)o[i]=i;for(int i=N-1;i>0;i--){int j=rnd(i+1),t=o[i];o[i]=o[j];o[j]=t;}
    for(int q=0;q<N;q++){int s=g[o[q]];g[o[q]]=0;if(!logic(g,G))g[o[q]]=s;}
    if(logic(g,G)!=G)continue;int st=steps,kept=0;for(int i=0;i<N;i++)kept+=g[i]>0;
    if(G==1&&kept<N/4){ } 
    printf("%d %d %d %d %d ",W,H,G,st,kept);for(int i=0;i<N;i++)putchar('a'+reg[i]);putchar(' ');for(int i=0;i<N;i++)putchar('0'+g[i]);putchar(' ');for(int i=0;i<N;i++)putchar('0'+sol[i]);putchar('\n');fflush(stdout);cnt--;}
}
