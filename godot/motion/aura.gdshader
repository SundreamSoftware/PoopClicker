shader_type canvas_item;
render_mode unshaded,blend_add;
uniform vec3 tint;
uniform float energy;
uniform float time;
void fragment(){
 vec2 p=UV*2.0-1.0;
 float r=length(p);
 float a=atan(p.y,p.x)+time*.22;
 float v=.58+.35*sin(a*11.0)+.17*sin(a*23.0+time*.72);
 float ray=pow(max(0.,v),4.)*.288;
 float fade=1.-smoothstep(.22,.99,r);
 float alpha=fade*(ray+exp(-3.9*r*r)*.64)*energy;
 COLOR=vec4(tint,alpha);
}
