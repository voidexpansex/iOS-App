#include "MistRadar.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>

static int64_t stamp(const char *v) {
    int y,m,d,h,n,s,tz,tm; char sign;
    if(!v||sscanf(v,"%d-%d-%dT%d:%d:%d%c%d:%d",&y,&m,&d,&h,&n,&s,&sign,&tz,&tm)!=9 ||
       sign!='+'||tz!=8||tm!=0||y<2000||y>2100||m<1||m>12||d<1||d>31||h>23||h<0||n<0||n>59||s<0||s>59)return -1;
    int days = 0;
    for(int i=1970;i<y;i++) days+=365+(i%4==0);
    int months[]={31,28+(y%4==0),31,30,31,30,31,31,30,31,30,31};
    if(d>months[m-1])return -1;
    for(int i=1;i<m;i++)days+=months[i-1];
    return (days+d-1)*1440+h*60+n-480;
}
static const char *tag(const char *s,const char *name) {
    const char *p=strstr(s,name);
    return p?p+strlen(name):NULL;
}
static double number(const char *s,const char *name) {
    const char *p=tag(s,name); if(!p)return NAN;
    char *end; double v=strtod(p,&end);
    return end!=p&&*end=='<'?v:NAN;
}
int mist_decode(const char *s,GridInfo *g,float *out,int cap) {
    if(!s||!g||!out||!strstr(s,"<dataid>O-A0059-001</dataid>")||
       !strstr(s,"<Reflectivity>dBZ</Reflectivity>")||!strstr(s,"TWD67")||
       !strstr(s,"先由西向東、再由南往北")||!strstr(s,"-999")||!strstr(s,"-99，"))return -1;
    double w=number(s,"<GridDimensionX>"),h=number(s,"<GridDimensionY>");
    if(!(w>=2&&h>=2&&w*h<=cap&&floor(w)==w&&floor(h)==h))return -2;
    *g=(GridInfo){(int)w,(int)h,number(s,"<StartPointLongitude>"),number(s,"<StartPointLatitude>"),
        number(s,"<GridResolution>"),stamp(tag(s,"<DateTime>")),stamp(tag(s,"<sent>"))};
    if(!(g->lon>100 && g->lon<130 && g->lat>0 && g->lat<30 && fabs(g->step-0.0125)<1e-8 &&
         g->valid>0 && g->issued>=g->valid))return -3;
    const char *p=tag(s,"<content>");
    if(!p)return -4;
    for(int i=0;i<w*h;i++){
        char *end;
        float z=strtof(p,&end);
        if(p==end||!isfinite(z)||(z!=-99&&z!=-999&&(z< -50||z>95)))return -5;
        out[i]=z;
        if(i+1<w*h && *end!=',')return -6;
        p=end+(i+1<w*h);
    }
    while(*p==' '||*p=='\r'||*p=='\n')p++;
    return strncmp(p,"</content>",10)==0?(int)(w*h):-7;
}
int mist_xy(GridInfo g,double lon,double lat,double *x,double *y){
    // Approximate regional TWD97/WGS84 -> TWD67 shift. Not a cadastral transformation.
    *x=(lon-807.8/(111320*cos(lat*0.01745329252))-g.lon)/g.step;
    *y=(lat+248.6/110750-g.lat)/g.step;
    return *x>=0&&*y>=0&&*x<g.width&&*y<g.height;
}
float mist_rate(float z) {
    if(!isfinite(z)||z<=-99)return -1;
    if(z<15)return 0;
    return powf(powf(10,fminf(z,55)/10)/200,0.625f);
}

// Robust block matching on clipped echo strength. Missing is never clear.
static float at(const float *a,int w,int h,int x,int y) {
    return x<0||x>=w||y<0||y>=h?-999:a[y*w+x];
}
static int match(const float *old,const float *recent,int w,int h,int x,int y,
                 int radius,int dt,float *vx,float *vy,float *trend,float *error) {
    int step=radius>32?3:1, count=0;
    int range=(dt*6+9)/10;
    double best=1e10;
    for(int dy=-range;dy<=range;dy++)for(int dx=-range;dx<=range;dx++){
        int used=0; double sum=0,change=0;
        for(int j=y-radius;j<=y+radius;j+=step)for(int i=x-radius;i<=x+radius;i+=step){
            float a=at(old,w,h,i-dx,j-dy),b=at(recent,w,h,i,j);
            if(a<=-99||b<=-99)continue;
            double delta=fmin(50,fmax(10,b))-fmin(50,fmax(10,a));
            sum+=fmin(15,fabs(delta));change+=delta;used++;
        }
        if(used<12)continue;
        double score=sum/used+0.011*(dx*dx+dy*dy)+4./sqrt(used);
        if(score<best){
            best=score;count=used;*vx=(float)dx/dt;*vy=(float)dy/dt;
            *trend=(float)(change/used/dt);*error=(float)(sum/used);
        }
    }
    return count;
}
static Motion estimate(const float *fields,int w,int h,const int64_t *t,int n,int x,int y,int radius){
    Motion m={0}; double vx=0,vy=0,energy=0,dz=0,weight=0,err=0;
    for(int i=n-1;i>0;i--){
        int dt=(int)(t[i]-t[i-1]);
        if(dt<4||dt>21)continue;
        float a=0,b=0,c=0,e=0;
        if(!match(fields+(i-1)*w*h,fields+i*w*h,w,h,x,y,radius,dt,&a,&b,&c,&e))continue;
        double q=(double)i/(1+e);
        vx+=a*q;vy+=b*q;energy+=q*(a*a+b*b);dz+=q*c;err+=q*e;weight+=q;m.pairs++;
    }
    if(weight>0){
        m.vx=vx/weight;m.vy=vy/weight;m.trend=fmax(-0.12,fmin(.12,dz/weight));
        m.scatter=sqrt(fmax(0,energy/weight-m.vx*m.vx-m.vy*m.vy))+err/weight/80;
    }
    return m;
}
static float fieldRate(const float *field,int w,int h,double x,double y,double growth,float *noise){
    if(x<0||x>w-1||y<0||y>h-1)return -1;
    int ix=(int)round(x),iy=(int)round(y),used=0,wet=0;
    double sum=0,q=0,minrate=1e6,maxrate=0;
    for(int j=iy-1;j<=iy+1;j++)for(int i=ix-1;i<=ix+1;i++){
        float z=at(field,w,h,i,j); if(z<=-99)continue;
        double v=mist_rate(z+growth);
        if(v>=0.3)wet++;
        double weight=1/(0.35+(x-i)*(x-i)+(y-j)*(y-j));
        sum+=weight*v;q+=weight;used++;
        minrate=fmin(minrate,v);maxrate=fmax(maxrate,v);
    }
    if(used<3)return -1;
    if(noise)*noise=fmin(1,(maxrate-minrate)/(1+sum/q));
    return wet==1&&used>=6?0:sum/q;
}
int mist_predict(const float *fields,int w,int h,const int64_t *times,int n,
                 int64_t now,double x,double y,int mode,double gauge,double distance,
                 double elevation,int age,Motion *m,float *rates,int length){
    if(!fields||!times||!m||!rates||n<6||n>12||length>121||length<1||
       w<4||h<4||w>2048||h>2048||!(x>=0&&x<w&&y>=0&&y<h))return -1;
    int64_t lag=now-times[n-1];
    if(lag<0||lag>20)return -2;
    int gaps=0;
    for(int i=1;i<n;i++){
        int64_t dt=times[i]-times[i-1];if(dt<=0||dt>25)return -3;
        if(dt>=15)gaps++;
    }
    *m=(Motion){0};
    if(mode)*m=estimate(fields,w,h,times,n,mode==1?w/2:(int)x,mode==1?h/2:(int)y,mode==1?42:26);
    if(mode&&m->pairs<3)return -4;
    const float *latest=fields+(n-1)*w*h;
    double scale=1;
    if(gauge>=0&&age>=0&&age<=15&&distance>=0&&distance<20&&fabs(elevation)<500){
        float r=fieldRate(latest,w,h,x,y,0,NULL);
        if(r>=0)scale+=0.55*exp(-distance/10-fabs(elevation)/250-age/15.)*
             (fmin(2,fmax(.5,(6*gauge+.5)/(r+.5)))-1);
    }
    float noise=0;fieldRate(latest,w,h,x,y,0,&noise);
    m->scatter+=noise*.045+gaps*.03+lag*.002;
    double px=x,py=y;
    Motion flow=*m;
    for(int i=0;i<length+lag;i++){
        if(mode==2&&i>0&&i%20==0&&px>=0&&py>=0&&px<w&&py<h){
            Motion upstream=estimate(fields,w,h,times,n,(int)px,(int)py,26);
            if(upstream.pairs>=3&&upstream.scatter<.21){
                flow.vx=.6*flow.vx+.4*upstream.vx;
                flow.vy=.6*flow.vy+.4*upstream.vy;
            }
        }
        if(i>=lag){
            double growth=mode==2?flow.trend*fmin(20,i):0;
            float rate=fieldRate(latest,w,h,px,py,growth,NULL);
            if(i-lag>60&&m->scatter>.15)rate=-1;
            rates[i-lag]=rate<0?-1:rate*(1+(scale-1)*exp(-(i-lag)/30.));
        }
        px-=flow.vx;py-=flow.vy;
    }
    return 0;
}
