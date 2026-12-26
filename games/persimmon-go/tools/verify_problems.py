#!/usr/bin/env python3
"""Checks the 60 small positions with a plain full-board search written in C, sharing no code with
tools/make_problems.py, scripts/problems.gd or scripts/rules.gd. Needs a C compiler.

Take in N (chapters 0, 1, 3) and save (2): every legal point and a pass for both sides on the whole
board. Only cut: a marked group with more breaths than the attacker has moves left cannot be taken
in time (one stone fills one breath). Two eyes / one eye (4, 5): every line inside the region, until
two passes or the group is taken; a line that repeats a position is cut, once as good for each side,
and both readings must name the same single move.
Usage: python3 games/persimmon-go/tools/verify_problems.py"""
import json, os, re, subprocess, sys, tempfile
from pathlib import Path

C = r"""
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
typedef struct { signed char c[81]; } B;
static int nb[81][4], nn[81]; static long nodes;
static int grp(const B*b,int p,int*st,int*libs){ char s[81]={0},l[81]={0}; int n=0,i=0,k=b->c[p]; *libs=0; st[n++]=p; s[p]=1;
  while(i<n){int q=st[i++]; for(int j=0;j<nn[q];j++){int r=nb[q][j]; if(b->c[r]==k){if(!s[r]){s[r]=1;st[n++]=r;}} else if(!b->c[r]&&!l[r]){l[r]=1;(*libs)++;}}} return n;}
static int put(const B*a,int p,int k,B*o){ if(a->c[p])return 0; *o=*a; o->c[p]=k; int st[81],l; for(int j=0;j<nn[p];j++){int r=nb[p][j]; if(o->c[r]==3-k){int n=grp(o,r,st,&l); if(!l)for(int i=0;i<n;i++)o->c[st[i]]=0;}} grp(o,p,st,&l); return l>0;}
static B hist[64]; 
static int seen(const B*b,int h){for(int i=0;i<h;i++)if(!memcmp(&hist[i],b,sizeof(B)))return 1;return 0;}
/* can `atk` (to move) take the group at m within n of its own moves? */
static int take(const B*b,int m,int atk,int n,int h){ nodes++; if(b->c[m]!=3-atk)return 1; if(!n)return 0; int st[81],l; grp(b,m,st,&l); if(l>n)return 0; hist[h]=*b;
  for(int p=0;p<81;p++){B o; if(!put(b,p,atk,&o)||seen(&o,h+1))continue; if(o.c[m]!=3-atk)return 1; if(n==1)continue; grp(&o,m,st,&l); if(l>n-1)continue; hist[h+1]=o; int held=0;
    for(int q=0;q<=81&&!held;q++){B w; if(q==81)w=o; else if(!put(&o,q,3-atk,&w)||seen(&w,h+2))continue; if(!take(&w,m,atk,n-1,h+2))held=1; hist[h]=*b; hist[h+1]=o;}
    if(!held)return 1;}
  return 0;}
static int reg[16],nr;
/* is the group at m (colour g) taken in the end? side to move k; rep = result of a repeating line */
static int fate(const B*b,int m,int g,int k,int passes,int h,int rep){ nodes++; if(b->c[m]!=g)return 1; if(passes>=2)return 0; if(h>40)return rep; hist[h]=*b; int want=(k!=g), any=0;
  for(int i=0;i<nr;i++){B o; if(!put(b,reg[i],k,&o))continue; int r; if(seen(&o,h+1)) r=rep; else r=fate(&o,m,g,3-k,0,h+1,rep); hist[h]=*b; if(r==want)return want; any=1;}
  (void)any; return fate(b,m,g,3-k,passes+1,h+1,rep);}
int main(void){ for(int p=0;p<81;p++){int r=p/9,c=p%9; if(r)nb[p][nn[p]++]=p-9; if(r<8)nb[p][nn[p]++]=p+9; if(c)nb[p][nn[p]++]=p-1; if(c<8)nb[p][nn[p]++]=p+1;}
  int id,ch,m,n; char s[90]; while(scanf("%d %d %d %d %d",&id,&ch,&m,&n,&nr)==5){ for(int i=0;i<nr;i++)scanf("%d",&reg[i]); scanf("%s",s); B b; for(int i=0;i<81;i++)b.c[i]=s[i]-'0'; int st[81],l,bad=0; nodes=0;
    for(int i=0;i<81;i++)if(b.c[i]){grp(&b,i,st,&l); if(!l)bad=1;}
    char w[2][400]={"",""}; int cnt[2]={0,0}, pre=0;
    if(ch==0||ch==1||ch==3){ if(n>1&&take(&b,m,1,n-1,0))pre=1; for(int p=0;p<81;p++){B o; if(!put(&b,p,1,&o))continue; int ok=o.c[m]!=2; if(!ok&&n>1){ok=1; hist[0]=b;hist[1]=o; for(int q=0;q<=81&&ok;q++){B x; if(q==81)x=o; else if(!put(&o,q,2,&x)||seen(&x,2))continue; if(!take(&x,m,1,n-1,2))ok=0; hist[0]=b;hist[1]=o;}} if(ok){cnt[0]++;sprintf(w[0]+strlen(w[0]),"%d ",p);} } }
    else if(ch==2){ if(!take(&b,m,2,2,0))pre=1; for(int p=0;p<81;p++){B o; if(!put(&b,p,1,&o))continue; hist[0]=b; if(!take(&o,m,2,2,1)){cnt[0]++;sprintf(w[0]+strlen(w[0]),"%d ",p);}} }
    else { int g=ch==4?1:2; for(int rep=0;rep<2;rep++){ hist[0]=b; int idle=fate(&b,m,g,2,1,1,rep); if(ch==4?!idle:idle)pre=1; for(int i=0;i<nr;i++){B o; hist[0]=b; if(!put(&b,reg[i],1,&o))continue; int f=fate(&o,m,g,2,0,1,rep); if(ch==4?!f:f){cnt[rep]++;sprintf(w[rep]+strlen(w[rep]),"%d ",reg[i]);}} } }
    int two=ch>=4; int good=!bad&&!pre&&cnt[0]==1&&(!two||(cnt[1]==1&&!strcmp(w[0],w[1])));
    printf("%s %02d ch%d n%d answers [%s]%s%s%s nodes=%ld\n",good?"ok ":"BAD",id,ch,n,w[0],two?w[1]:"",pre?" premise-fails":"",bad?" breathless":"",nodes); fflush(stdout);} return 0;}
"""
src = (Path(__file__).resolve().parents[1] / "scripts/problems.gd").read_text()
rows = [json.loads(x) for x in re.findall(r'^\s*(\{"chapter".*?\}),', src, re.M)]
assert len(rows) == 60, len(rows)
feed = []
for i, r in enumerate(rows):
    cells = ["0"] * 81
    for p in r["black"]: cells[p] = "1"
    for p in r["white"]: cells[p] = "2"
    reg = r.get("region", [])
    feed.append(" ".join(map(str, [i, r["chapter"], r["mark"], r["n"], len(reg), *reg])) + " " + "".join(cells))
with tempfile.TemporaryDirectory() as d:
    c, exe = os.path.join(d, "v.c"), os.path.join(d, "v")
    Path(c).write_text(C)
    subprocess.run(["cc", "-O2", "-o", exe, c], check=True)
    jobs = [subprocess.Popen([exe], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True) for _ in range(6)]
    for k, j in enumerate(jobs):
        j.stdin.write("\n".join(feed[k::6]) + "\n"); j.stdin.close()
    out = sorted("".join(j.stdout.read() for j in jobs).splitlines(), key=lambda s: s[4:6])
print("\n".join(out))
stored = [int(x) for x in re.search(r"const ANSWERS := \[(.*?)\]", src, re.S).group(1).split(",")]
found = [int(m.group(1)) if (m := re.search(r"answers \[(\d+) \]", l)) else -1 for l in out]
if stored != found:
    sys.exit(f"stored answers differ: {[i for i in range(60) if stored[i] != found[i]]}")
good = sum(l.startswith("ok") for l in out)
print(f"checks={len(out)} good={good}")
sys.exit(good != 60)
