#version 300 es
precision highp float;
in vec3 tint;
in float glow;
out vec4 color;
void main(){
    vec2 a=gl_PointCoord*2.-1.;
    float d=dot(a,a);
    float power=mix(1.-smoothstep(.05,1.,d),exp(-d*5.)*.38+1.2*exp(-d*48.),glow);
    color=vec4(tint*power,1.);
}
