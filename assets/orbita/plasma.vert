#version 300 es
precision highp float;
uniform vec2 screen;
uniform vec3 primary,deep;
uniform float t,pulse;
uniform int style,layer;
out vec3 tint;
out float glow;
const float PI=3.14159265;
const float TAU=6.2831853;
mat2 rot(float a){return mat2(cos(a),-sin(a),sin(a),cos(a));}
float rnd(float x){return fract(sin(x*17.347)*4375.54);}
void main(){
    float id=float(gl_VertexID);
    float seed=rnd(id+43.);
    float size=1.;
    float px=screen.x*.3125;
    vec2 pos=vec2(0.);
    glow=0.;
    if(layer==0){
        float u=mod(id,350.)/350.;
        float v=floor(id/350.)/149.;
        float a=u*TAU+.132*t;
        if(style==1){
            // Foreshortened accretion disk with a strongly lensed far side.
            a+=t*(1.10-.85*v);
            float radius=.756+.484*pow(v,1.45)+.004*seed;
            vec3 w=vec3(cos(a),.195*sin(a),sin(a)*.98)*radius;
            float lens=.73*pow(max(-sin(a),0.),2.5)*(1.-v*.68);
            w.y-=lens*1.18;
            w.y+=.045*sin(a*7.+3.*v+.53*t)*v+.041*seed;
            pos=rot(.33)*w.xy;
            float stripe=pow(abs(cos(21.*v+.26*sin(a*4.+v))),10.);
            float light=(.2+.78*stripe)*(.64+.36*seed)*(.66+.36*cos(4.*a+.81*t+7.*v));
            if(w.z<0.) light*=smoothstep(.736,.758,length(pos));
            tint=mix(primary,deep,smoothstep(.24,.94,v))*light*(1.-.84*v);
            size=1.18+seed*.84;
        }else if(style==2){
            // Three braided helices, wrapped around an inclined axis in 3D.
            float band=mod(floor(id/350.),3.);
            float angle=a*3.+t*.36+band*TAU/3.;
            float b=(v-.5)*.84+sin(angle)*.65;
            float radius=.94*(.72+.13*sin(2.*angle+4.*v)+.11*cos(v*9.+angle));
            vec3 w=vec3(cos(b)*cos(a),sin(b),cos(b)*sin(a))*radius;
            w.yz=rot(t*.16+.4)*w.yz;
            w.xy=rot(.68-.24*cos(.28*t))*w.xy;
            pos=w.xy;
            float z=w.z*.5+.5;
            float stripe=.4+.54*pow(abs(sin(10.*v+1.7*angle)),6.);
            tint=mix(deep,primary,clamp(.15+band*.27+.34*z,0.,1.))*stripe*(.16+.77*z)*(.66+.34*seed);
            size=1.+.61*z+.75*stripe;
        }else{
            // Nexo's turbulent spherical lattice, with asymmetric surface highlights.
            float b=(v-.5)*PI;
            b+=.22*sin(3.*a+t*.44+3.2*v)*cos(b)+.14*sin(6.*a-2.2*b-t*.61)*cos(b);
            float amp=sin(3.*a+2.*b+t*.52)*sin(5.*b-t*.56);
            float radius=.88+.092*amp+.03*cos(4.*a-7.*b+t*.21);
            vec3 w=vec3(cos(b)*cos(a),sin(b),cos(b)*sin(a))*radius;
            w.yz=rot(.22*sin(.28*t)+.18)*w.yz;
            w.xy=rot(.42+.12*sin(.41*t))*w.xy;
            float z=w.z*.5+.5;
            pos=w.xy;
            float wave=.5+.5*cos(17.*b+2.2*sin(3.*a+t*.29)+t*.64);
            float k=wave*wave*wave*wave;
            size=(1.07+.93*z+.81*k+.28*seed);
            tint=mix(deep,primary,clamp(.12+.56*z+.31*amp,0.,1.))*(.115+.235*z+.38*k)*(.58+.42*seed);
            if(seed>.984){size*=1.86;tint+=.36*primary;glow=.24;}
        }
    }else if(layer==1){
        float a=rnd(id+21.)*TAU+t*.15;
        float b=acos(2.*seed-1.);
        vec3 p=vec3(sin(b)*sin(a),cos(b),sin(b)*cos(a));
        p.xy=rot(-.17*t)*p.xy;
        pos=p.xy*(.33+pow(rnd(id+37.),.36)*.73);
        float lum=rnd(id+71.);
        size=1.3+lum*1.9;
        tint=mix(primary,vec3(1.),.32)*(.12+.58*lum)*(.64+.36*p.z);
        if(lum>.974){glow=.65;size*=2.6;}
        if(style==1) tint*=.6*smoothstep(.737,.92,length(pos));
    }else{
        float s=mod(id,1500.)/1500.;
        float group=floor(id/1500.);
        float angle=(s+.073*t*(.72+.19*group)+group*.26)*TAU;
        float b=.26+sin(.25*t+group)*.12;
        vec3 v=vec3(cos(angle),sin(angle)*b,sin(angle)*sqrt(1.-b*b));
        v.xy=rot(.41+group*1.045+.15*cos(t*.23+group))*v.xy;
        pos=v.xy*(1.06+.051*group);
        float lum=pow(s,9.);
        float bright=(.11+lum*.82)*(v.z<0.?.17:1.);
        size=1.5+1.6*lum;
        tint=mix(primary,vec3(1.),lum*.35)*bright;
        if(s>.9985){size*=5.;glow=.93;tint=primary*.68;}
        if(style==1) tint*=smoothstep(.87,1.2,length(pos));
    }
    gl_Position=vec4(pos*vec2(.625,-.625)*(1.+pulse*.056),0.,1.);
    float physical=size*px/172.;
    if(physical<1.) tint*=physical*physical;
    gl_PointSize=max(1.,physical);
}
