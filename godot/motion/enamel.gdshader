shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying vec3 local;
varying vec3 pigment;
varying float material_id;
uniform float charge=0.0;
void vertex(){
 local=VERTEX;
 pigment=COLOR.rgb;
 material_id=COLOR.a;
}
void fragment(){
 vec3 n=normalize(NORMAL);
 vec3 eye=normalize(VIEW);
 vec3 r=reflect(-eye,n);
 float edge=pow(1.0-abs(dot(eye,n)),3.0);
 float l=max(dot(n,normalize(vec3(-0.45,0.78,0.62))),0.0);
 float k=dot(n,normalize(vec3(0.7,0.95,-0.4)));
 vec3 p=local;
 vec3 c=pigment;
 float highlight=pow(max(0.0,dot(r,normalize(vec3(-0.32,0.68,0.82)))),12.0);
 float glint=pow(max(0.0,dot(r,normalize(vec3(0.70,0.6,0.11)))),22.0);
 float line=dot(normalize(vec3(0.32,1.0,0.06)),r);
 float band=smoothstep(.04,.11,line)-smoothstep(.19,.28,line);
 if(material_id<.12){
   float t=(p.y+p.z*.53)*41.0+sin(2.4*p.x+5.0*p.y)+0.3*sin(p.x*7.0+p.z*10.0);
   float grain=.93+.08*sin(t)+.05*sin(t*2.7)+.035*sin(5.5*t);
   c=c*grain*(.66+.55*l)+vec3(1.,.51,.1)*highlight*.15;
   c+=vec3(.23,.095,.03)*edge;
 }else if(material_id<.45){
   float v=0.68+.46*l+.22*band+.22*max(0.0,k)+.09*sin(6.7*line);
   c=c*v;
   c+=vec3(1.,.93,.79)*(.45*highlight+.53*glint+.17*band+.34*edge+.50*pow(max(0.,line),10.));
   c+=vec3(.21,.10,.01)*l*max(0.,r.y);
 }else if(material_id<.68){
   float val=.62+.55*l+max(0.,r.y)*.45;
   c=c*val+.25*c+vec3(.45,.69,1.)*edge+vec3(1.,.9,.85)*(highlight+glint);
 }else if(material_id<.85){
   c= mix(c,vec3(1.,.86,.28),charge);
 }else {
   c=c*(.60+.35*l);
 }
 c+=charge*vec3(.22,.103,.015)*(0.5+.5*n.y);
 ALBEDO=clamp(c,vec3(0.0),vec3(1.0));
}
