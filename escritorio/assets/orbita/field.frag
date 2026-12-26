#version 300 es
precision highp float;
in vec2 uv;
uniform vec2 screen;
uniform vec3 primary,deep;
uniform float t, pulse;
uniform int style;
out vec4 color;
const float tau=6.283185307;
float sq(float a){return a*a;}
float line(float x,float width){return exp(-sq(x/width));}
float rng(vec2 p){
    vec3 v=fract(p.xyx*vec3(.1031,.1030,.0973));
    v+=dot(v,v.yzx+33.33);
    return fract((v.x+v.y)*v.z);
}
void main(){
    float n=screen.x*.3125;
    vec2 p=(uv-.5)*3.2;
    float r=length(p);
    if(r>1.599) { color=vec4(0.);return; }
    vec3 c=vec3(.037,.027,.04)+deep*.09*exp(-r*r*.49);
    float a=atan(p.y,p.x);
    float sweep=sin(a*3.+t*.5+sin(4.*a-.8*t))*.5+.5;
    float core=style==1?.752:1.;
    float dr=abs(r-core);
    c+=deep*(.26+.26*sweep)*exp(-7.*dr)+primary*(.09+.08*sweep)*exp(-17.*dr);
    c+=primary*.15*exp(-dr*n*.9);
    // Horizontal diffusion, a restrained atmospheric glow and a dark core.
    c+=primary*.054*exp(-96.*abs(p.y))*exp(-r*.38);
    c+=deep*.082*exp(-11.*abs(p.y))*exp(-r*.52);
    if(r<core){
        float z=sqrt(max(0.,1.-sq(r/core)));
        c*=.48+.52*pow(r/core,3.);
        c+=deep*(.27*exp(-4.*z)+.1*exp(-r*r*6.));
        c+=primary*.135*exp(-5.*z);
    }
    if(style==1){
        c*=smoothstep(.704,.759,r)*.91+.09;
        float az=a+.24*t;
        float spark=.52+.48*cos(az*5.+sin(az*3.));
        c+=primary*(.37+.41*spark)*exp(-dr*80.);
        c+=deep*(.43+.27*spark)*exp(-dr*15.)*smoothstep(.705,.76,r);
        c+=primary*.45*line((r-.756)*n,1.4);
    }
    if(style==2){
        c+=primary*.27*line((r-.936)*n,1.25);
        c+=deep*.18*line((r-.858)*n,1.);
    }
    if(r>1.185){
        float f=fract(a/tau+.25);
        float q=fract(f*4.+.5)-.5;
        float pattern=abs(q);
        float spin=fract(f-.021*t);
        float ring=.31*line((r-1.238)*n,.86)
                  +.19*line((r-1.363)*n,.97)
                  +.17*line((r-1.482)*n,1.);
        // Three scales of ticks, indexed to the cardinal points.
        float tick=abs(fract(f*180.+.5)-.5);
        float major=1.-step(.06,abs(fract(f*12.+.5)-.5));
        float mid=1.-step(.06,abs(fract(f*60.+.5)-.5));
        float l=.022+mid*.019+major*.047;
        float d=max(abs(r-(1.407+.5*l))-.5*l,0.);
        ring+=(.3+.18*mid+.44*major)*line(tick*n*.052,1.+.68*major)*line(d*n,.94);
        ring+=line((r-1.285)*n,1.3)*(.70*step(.108,pattern)*step(pattern,.391));
        ring+=line((r-1.525)*n,1.2)*.56*step(.37,pattern);
        float dashed=step(.32,fract(spin*30.));
        ring+=line((r-1.322)*n,.92)*dashed*.20*smoothstep(.14,.91,spin);
        float flare=length(p-vec2(cos(.18*t-1.),sin(.18*t-1.))*1.285)*n;
        c+=primary*(ring+.82*exp(-flare*.17)) + vec3(1.)*line(flare,2.5);
        c+=deep*.81*line((r-1.528)*n,2.8)*step(.043,pattern)*step(pattern,.156);
        float cut=abs(r-1.503)+abs(q)*2.4;
        c+=primary*(1.-smoothstep(.033,.043,cut))*.78;
    }
    c+=primary*pulse*.76*exp(-abs(r-(1.-pulse)*1.59)*48.);
    c+=.005*(rng(floor(uv*screen))-.5);
    float alpha=1.-smoothstep(1.153,1.596,r);
    color=vec4(min(c,vec3(1.))*max(alpha,smoothstep(.15,.48,dot(c,vec3(.333)))),
        max(alpha,smoothstep(.015,.22,max(c.r,max(c.g,c.b)))*(1.-smoothstep(1.554,1.59,r))));
}
