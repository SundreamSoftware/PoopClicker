shader_type canvas_item;
render_mode unshaded;
uniform float time=0.0;
uniform float strength=0.0;
uniform float spread=1.0;
uniform bool tinted = false;
uniform bool crowned = false;
uniform vec4 depth : source_color;
uniform vec4 foam : source_color;
uniform vec4 current = vec4(5.0, 1.85, 1.0, 0.12);
void fragment(){
 vec2 p=UV*2.0-1.0;
 p.y*=1.08;
 p/=spread;
 float r=length(p);
 float a=atan(p.y,p.x);
 float spin=1.6*time+1.5*pow(min(1.20,time),2.0)+.76*max(time-1.20,0.);
 spin *= current.z;
 float phase=a-spin+current.y*log(max(.002,r)+.10);
 float t=phase*current.x;
 float swell=.019*sin(11.*a-spin*3.0)+.018*sin(19.*a-3.1*spin);
 float border=.685+current.w*cos(t)+swell;
 float f=border-r;
 float wave=sin(t+.42*sin(t*2.+3.4*r)+.19*sin(t*5.-3.*r));
 float v1=.5+.5*wave;
 float v2=.5+.5*sin(2.*t-3.6*r+.58*sin(a*7.+phase*2.));
 float v3=.5+.5*cos(t*4.0-10.*r+.7*sin(a*3.+t));
 float q=(.66*v1+.25*v2+.09*v3);
 vec3 c=mix(vec3(.018,.126,.52),vec3(.025,.68,1.),q);
 c=mix(c,vec3(.17,.95,1.),smoothstep(.66,.93,q));
 c*=.43+.64*smoothstep(.03,.46,r);
 c+=vec3(.32,.68,.94)*pow(v2,12.)*.58+vec3(.32,.61,.8)*pow(v3,20.)*v1;
 c+=vec3(.16,.42,.71)*pow(.5+.5*sin(22.0*r+sin(t)+a*2.0-6.0*time),9.)*.58;
 c=mix(c,vec3(.4,.96,1.),smoothstep(-.05,.14,-f+.1)*.65);
 c+=vec3(.80,.98,1.)*pow(1.-smoothstep(.0,.075,abs(f-.037)),2.);
 c+=vec3(.96,1.,1.)*smoothstep(.89,.97,q);
 c+=vec3(.09,.49,.79)*exp(-r*r*5.0);
 float alpha=smoothstep(-.005,.014,f)*smoothstep(.016,.16,r);
 float mist=exp(-max(0.,-f)*17.)*.46;
 c=mix(vec3(.045,.65,1.),c,smoothstep(-.06,.02,f));
 if (tinted) {
    vec3 palette=mix(depth.rgb,foam.rgb,smoothstep(.22,.96,q));
    float luma=dot(c,vec3(.22,.64,.14));
    c=palette*(.24+.88*luma)+vec3(.90)*smoothstep(.97,1.9,luma);
 }
 if (crowned) {
    float wavefront = 1. - smoothstep(.02,.16,abs(r-1.6*(time-1.04)));
    c += vec3(1.,.72,.24)*wavefront;
 }
 COLOR=vec4(c,strength*max(alpha,mist*smoothstep(.06,.27,r)));
}
