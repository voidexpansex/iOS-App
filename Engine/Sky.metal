#include <metal_stdlib>
using namespace metal;

static float rand2(float2 p) {
    float3 q=fract(float3(p.xyx)*float3(.1031,.1030,.0973));
    q+=dot(q,q.yzx+33.33);
    return fract((q.x+q.y)*q.z);
}
static float noise2(float2 p) {
    float2 i=floor(p), f=fract(p);
    f=f*f*(3.-2.*f);
    return mix(mix(rand2(i),rand2(i+float2(1,0)),f.x),
               mix(rand2(i+float2(0,1)),rand2(i+1.),f.x),f.y);
}
static float field(float2 p) {
    float sum=0, amp=.508;
    for(int i=0;i<6;i++) {
        sum+=amp*noise2(p);
        p=float2(1.64*p.x+1.23*p.y,-1.23*p.x+1.64*p.y)+3.71;
        amp*=.5;
    }
    return sum;
}
static float streaks(float2 p,float time,float speed,float wind) {
    p.x-=p.y*wind;
    p=float2(p.x*112,p.y*4.9-time*speed);
    float h=rand2(floor(p));
    float2 s=fract(p);
    return step(.68,h)*(1.-smoothstep(.015,.10,abs(s.x-.1-.78*h)))*(1.-smoothstep(.02,.49,abs(s.y-.5)));
}
[[ stitchable ]] half4 terrain(float2 position, half4 src, float2 size, float t, float cloud,
    float rain, float2 sun, float alt, float phase, float wind, float visibility, float shift, float disk) {
    float2 p=position/size;
    float day=smoothstep(-.105,.014,alt);
    float wet=saturate(rain*.29);
    float fog=saturate(1.-visibility*.083);
    float slope=clamp(wind*.016,-.53,.53);
    // Refract through flattened droplets on the foreground pane.
    float2 cell=p*float2(21,15);
    float seed=rand2(floor(cell));
    float2 q=fract(cell)-float2(.23+.56*fract(133.*seed),.23+.49*fract(171.*seed));
    q.y*=.84+.13*sin(seed*51.);
    float rad=length(q)/(.06+.12*fract(seed*73.));
    float lens=step(.92-wet*.14,seed)*(1.-smoothstep(.87,1.,rad))*smoothstep(0.,.45,rain);
    p+=q*lens*.24;
    float2 ray=(p-sun/size)*float2(size.x/size.y,1.);
    float r=length(ray);
    float3 horizon=mix(float3(.17,.28,.405),mix(float3(1.,.67,.44),float3(.926,.957,1.),smoothstep(.0,.37,alt)),day);
    float3 zen=mix(float3(.033,.077,.159),mix(float3(.242,.599,.858),float3(.51,.638,.71),cloud),day);
    float3 sky=mix(zen,horizon,smoothstep(-.05,.72,p.y));
    float glow=(exp(-7.*r)+exp(-38.*r))*disk;
    sky+=glow*mix(float3(.095,.14,.21),float3(.95,.715,.389),day);
    if(alt<-.0444444) {
        float2 polar=p-float2(.89,-.21);
        float a=atan2(polar.y,polar.x)+shift*shift*.32;
        float stretch=sin(shift*3.14159);
        float2 star=float2(a*(50.-41.*stretch),length(polar)*154.);
        float2 streak=fract(star)-.5;
        streak.x*=1.-.88*stretch;
        sky+=(1.-day)*step(.99-stretch*.047,rand2(floor(star)))*(1.-smoothstep(.03,.28,length(streak)));
        float3 normal=normalize(float3(ray/.061,sqrt(max(.0001,1.-r*r/.003721))));
        float lite=smoothstep(-.05,.05,dot(normal,float3(sin(phase*6.283),0.,-cos(phase*6.283))));
        sky=mix(sky,float3(.14,.18,.25)+lite*(.7+noise2(ray*220.)*.15),disk*(1.-smoothstep(.059,.062,r)));
    } else sky+=disk*(1.-smoothstep(.051,.055,r));
    // Two wind-sheared cloud decks. Sample optical thickness toward the sun for a silver edge.
    for(int i=0;i<2;i++) {
        float2 uv=p*float2(3.25+i*.6,6.2+3.8*i)+float2(-t*wind*(.00098+i*.00087),i*68.+.004*t);
        float thickness=field(uv);
        float density=smoothstep(.01,.25,thickness-.672+cloud*.465+wet*.08);
        float shadow=field(uv-normalize(ray+.00001)*.102);
        float rim=saturate(.51+(thickness-shadow)*4.-thickness*.45);
        // Warm scattering near the horizon and a cooler, optically thick underside.
        float edge=(1.-smoothstep(.27,.82,density))*rim;
        float3 albedo=mix(zen*.62,horizon*1.12,saturate(rim+.14));
        albedo*=1.-.24*wet*density;
        albedo+=glow*day*(.3+.5*edge)*mix(float3(1.,.59,.30),float3(1.,.95,.89),smoothstep(0.,.36,alt));
        sky=mix(sky,albedo,density*(.73+.19*i));
    }
    for(int i=0;i<5;i++) {
        float z=float(i)/4.;
        float ridge=.435+.32*z+.13*p.x+.197*field(float2(p.x*3.+17.*i,4.*i));
        float mist=smoothstep(ridge,ridge+.124,p.y);
        float3 rock=mix(float3(.14,.258,.29),float3(.029,.124,.169),z)*(.28+.72*day);
        rock+=noise2(p*float2(116.,35.))*.046*day;
        float cover=noise2(float2(4.*p.x-.002*t*wind,z*2.1+1.));
        rock*=1.-.35*day*smoothstep(.42,.69,cover)*cloud;
        float3 valley=mix(rock,horizon,saturate(.16+mist*.23+(.44-z*.44)+fog*.17));
        sky=mix(sky,valley,smoothstep(ridge-.003,ridge+.001,p.y));
    }
    sky=mix(sky,horizon,(.045+.56*fog)*smoothstep(.07,.8,p.y));
    float streak=streaks(p,t,3.7,slope)+streaks(p*1.52+7.,t,7.4,slope);
    sky+=streak*(.08+wet*.26)*smoothstep(.0,.48,rain);
    sky+=lens*(smoothstep(.52,.94,rad)*.28-.156+exp(-length(q+float2(.04,.06))*56.)*.85);
    // Keep the typography region readable in every weather state.
    sky=mix(sky,mix(zen,float3(.94,.967,.986),day),.58*(1.-smoothstep(.16,.74,p.x))*(1.-smoothstep(.54,.71,p.y)));
    return half4(half3(saturate(sky)),1.0h)*src.a;
}
