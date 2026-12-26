#version 300 es
out vec2 uv;
void main(){
    vec2 xy=vec2(float((gl_VertexID<<1)&2), float(gl_VertexID&2));
    uv=vec2(xy.x,1.-xy.y);
    gl_Position=vec4(xy*2.-1.,0.,1.);
}
