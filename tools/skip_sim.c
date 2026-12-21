#include <stdio.h>
#include <stdlib.h>
#include <math.h>
double q[1000]; int pts[1000], vhard[1000];
static unsigned long long s=88172645463325252ULL;
static double rnd(){s^=s<<13;s^=s>>7;s^=s<<17;return (s>>11)*(1.0/9007199254740992.0);}
// strat: 0 none, 1 hard-only (use+buy on very hard), 2 greedy (skip everything possible, buy whenever affordable), 3 greedy but never buy
// cap: max open holes (999 = no cap)
typedef struct {double y100,ylap1,ylap3,used,bought,holesLeft,ptsLap1;} R;
R run(int strat,int cap,int trials){
 R r={0};
 for(int t=0;t<trials;t++){
  double cars=0,points=0; int skips=5; int got100=0; double lap1=0;
  for(int lap=0;lap<3;lap++){
   char done[1000]={0}; int hl[1000],nh=0,tgt=0,bought=0,seenPrev=0,gaveForThis=0;
   while(tgt<1000){
     // decide skips
     for(;;){
       if(tgt>=1000||strat==0||nh>=cap)break;
       if(strat==1&&!vhard[tgt])break;
       if(skips==0){ if(strat==3)break; int price=300+150*bought; if(points<price)break; points-=price;bought++;r.bought+=1;skips++; }
       skips--;r.used+=1;hl[nh++]=tgt;tgt++;seenPrev=0;gaveForThis=0;while(tgt<1000&&done[tgt])tgt++;
     }
     if(tgt>=1000)break;
     if(!got100&&lap==0&&tgt>=100){r.y100+=cars;got100=1;}
     double qp = tgt>0? q[tgt-1]:0;
     double pt=q[tgt]+qp; for(int i=0;i<nh;i++)pt+=q[hl[i]];
     double w=ceil(log(1-rnd())/log(1-pt)); cars+=w; points+=0.1*w; // rare plates ~0.1/car
     double x=rnd()*pt;
     if(x<q[tgt]){done[tgt]=1;points+=pts[tgt];tgt++;seenPrev=0;gaveForThis=0;while(tgt<1000&&done[tgt])tgt++;}
     else if((x-=q[tgt])<qp){ if(++seenPrev>=3&&!gaveForThis){skips++;gaveForThis=1;} }
     else { x-=qp; for(int i=0;i<nh;i++){if(x<q[hl[i]]){done[hl[i]]=1;points+=pts[hl[i]];hl[i]=hl[--nh];break;} x-=q[hl[i]];} }
   }
   points+=9999;
   if(lap==0){lap1=cars;r.holesLeft+=nh;r.ptsLap1+=points;}
  }
  r.ylap1+=lap1; r.ylap3+=cars;
 }
 double k=1.0/trials/300/365; r.y100*=k;r.ylap1*=k;r.ylap3*=k;r.used/=trials;r.bought/=trials;r.holesLeft/=trials;r.ptsLap1/=trials;
 return r;}
int main(){FILE*f=fopen("q.txt","r");for(int i=0;i<1000;i++){if(fscanf(f,"%lf",&q[i])!=1)return 1;double pm=q[i]*1e6;
  int L=pm<508?5:pm<915?4:pm<1179?3:pm<4065?2:1; vhard[i]=L==5; int P[]={0,50,80,100,150,200}; pts[i]=P[L];}
 const char*N[]={"no skips","hard-only","greedy+buy","greedy no-buy"};
 int caps[]={999,3};
 for(int c=0;c<2;c++)for(int st=0;st<4;st++){R r=run(st,caps[c],300);
   printf("cap=%-3s %-14s 100:%5.2fy lap1:%5.2fy 3laps:%5.1fy used/3laps:%5.0f bought:%5.0f holesLeftLap1:%4.1f ptsLap1:%6.0f\n",caps[c]==999?"inf":"3",N[st],r.y100,r.ylap1,r.ylap3,r.used,r.bought,r.holesLeft,r.ptsLap1);}
}
