extends RefCounted
## Material responses in local grid coordinates. The same pass is used in the
## library, on the map, and on the floor of the orbit inspector.
const CODE:="""
const int FIRE=0;
const int CHARM=1;
const int ACID=2;
const int VOID=3;
const int HOLY=4;
const int BLOOD=5;
const int FROST=6;
const int SLIME=7;
const int SMOKE=8;
const int WATER=9;
const int MAGIC=10;
float sq(float x){return x*x;}
float spark(vec2 q){
 vec2 z=abs(q);
 return exp(-length(q)*5.)+.93*exp(-min(z.x,z.y)*31.-max(z.x,z.y)*3.2);
}
float heart(vec2 q){
 q.x=abs(q.x);
 return feather(.91,1.,length(vec2(q.x*1.14,q.y+.43*sqrt(q.x)-.23)));
}
float crystal(vec2 q){
 vec2 z=abs(q);
 float bevel=z.y+max(z.x-.54,0.)*2.17;
 return feather(.86,1.,bevel)*(.23+.36*step(0.,q.y)+.24*step(.54,z.x)+.48*ridge(q.y,.13)+.45*ridge(bevel-.88,.1));
}
// Localized suspended motes and raised droplet menisci. Grid jitter is seeded.
vec3 cells(vec2 uv,float coverage,float age){
 vec2 cell=floor(uv);
 float key=cell.x+cell.y*61.;
 float off=hash(key);
 vec2 q=fract(uv)-.5+.43*(vec2(hash(key+8.),hash(key+39.))-.5);
 float cycle=fract(age*(.55+.43*off)+off*8.);
 float rad=.055+.245*hash(key+72.)*sqrt(cycle);
 float dist=length(q)/rad;
 float visible=step(off,coverage)*feather(.81,1.,cycle);
 float spec=feather(.13,.49,length(q/rad+vec2(.32,.39)));
 return vec3(feather(.84,1.,dist),ridge(dist-.83,.17),spec)*visible;
}
vec4 surface_water(vec2 uv,float line,float foam,vec3 tint,float speed){
 float t=seconds*speed;
 float low=mist(uv*1.24+vec2(-t*.68,.16*t));
 float ripples=sin(uv.x*12.-t*6.3+low*6.+uv.y*2.7);
 float crosswave=sin(uv.y*19.+uv.x*4.-t*1.5+low*7.);
 float slope=.54*ripples+.22*crosswave+.44*low;
 float caustic=ridge(slope-.46,.105)*.44+ridge(slope+.25,.058)*.30;
 float glint=pow(sat(.48+.57*slope),8.);
 vec3 deep=tint*vec3(.14,.39,.58);
 vec3 aqua=tint*vec3(.86,1.52,1.16)+vec3(.01,.15,.10);
 vec3 c=mix(deep,aqua,sat(.18+.57*low+.22*ripples+.32*line));
 c+=vec3(.38,.72,.78)*(caustic+.24*glint);
 float froth=sat(foam*(.30+1.14*low)+line*.48);
 c=mix(c,vec3(.90,.99,1.),froth);
 return vec4(c,.54+.16*low+.24*glint+froth*.57);
}
// Projectile, ribbon and fan all have an axial distance and a transverse
// coordinate. Their material governs speed, breakup, refraction and the nose.
vec4 stream(vec2 p,vec3 tint){
 float t=seconds;
 bool fan=form==BREATH;
 bool dart=form==MISSILE;
 float len=flying?min(reach*progress,dart?1.56:2.76):reach;
 float x=p.x+len;
 float u=sat(x/max(.001,len));
 float h=flying?(dart?.154:.33):fan?.068+u*.96:.115;
 float y=p.y/h;
 float w=abs(y);
 float run=smoothstep(-.055,.055,x);
 float lead=fan?min(len,front*len):len;
 float tip=x-lead;
 float field=mist(vec2(x-t*2.,y*.64));
 float sw=field-.5;
 float edge=feather(-.03,.10,tip);
 float jet=run*edge;
 float head=length(p)/h;
 float endcap=flying?feather(.65,1.,head):0.;
 float tail=flying?smoothstep(.0,.88,u):1.;
 float line=feather(.14,1.,w);
 float value=0.;
 vec3 col=tint;
 if(family==WATER){
  // Pressure jet separates into several translucent stream sheets. A rolling
  // wave at their leading edge cuts across the current instead of tapering.
  float scroll=x-3.45*t;
  float swing=sin(scroll*4.7+y*5.)*.055+sin(scroll*2.75-y*8.)*.057;
  float crossflow=y+swing+sw*.27;
  float tongue=cos(crossflow*(fan?12.:5.)+x*.54+.4*sin(scroll*3.));
  float breakage=mist(vec2(scroll*1.32,crossflow*3.6));
  float channel=feather(.79,1.05,abs(crossflow)+.19*(breakage-.45));
  float breakers=mist(vec2(x*4.41-3.5*t,p.y*5.1+sin(3.*t)))-.5;
  float crest=tip+.35*sq(y)*h+.43*sw+.063*sin(y*12.+t*4.1)+.21*breakers;
  float bands=ridge(sin(crossflow*7.+.45*sin(scroll*3.)),.24);
  float top=ridge(crest+.05,fan?.094:.065)*(.78+.72*breakers);
  float white=top*.78+ridge(crest+.26,.062)*.44+ridge(tongue-.81,.13)*.48*breakage;
  float wake=ridge(abs(crossflow)-.83,.092)+bands*.48+ridge(crest+.56,.069)*.59;
  vec4 water=surface_water(vec2(x*1.16,crossflow*.88),wake,white,tint,1.62);
  float strands=fan?.61+.39*smoothstep(-1.,.23,tongue+sw*.84):1.;
  float body=channel*feather(.015,.17,crest)*strands;
  vec3 foam=cells(vec2(scroll*5.,p.y*6.),.78,t*.86);
  float drops=(foam.x*.58+foam.y*.48+foam.z)*feather(.1,.46,abs(crest))*feather(.82,1.25,w);
  float froth=ridge(breakers-.046,.058)*feather(.016,.36,abs(crest))*feather(.78,1.06,w);
  drops+=froth*.55;
  value=water.a*body+drops+top*feather(.82,1.,w)*.68;
  col=mix(water.rgb,vec3(.89,.99,1.),sat(drops+top*.57));
  if(flying){
   float bead=length(p/vec2(h*1.46,h));
   col=mix(col,tint*.69+vec3(.08,.26,.22)+vec3(ridge(bead-.82,.16)+.88*feather(.02,.28,length(p/h+vec2(-.33,.34)))),feather(.8,1.,bead));
   value=max(value*tail,feather(.8,1.,bead));
  }
  return vec4(col,value*run*feather(.26,.55,tip));
 }
 if(family==FROST){
  float shards=0.;
  float snow=0.;
  for(int i=0;i<3;i++){
   float j=float(i);
   vec2 uv=vec2(x*(1.26+j*.42)-t*(3.2+j*1.65),y*(1.45+j*.75)+j*.45);
   vec2 tile=floor(uv);
   float seed=hash(dot(tile,vec2(19.,31.))+j*37.);
   vec2 q=(fract(uv)-.5)*vec2(2.12,3.6);
   q.y+=q.x*(seed-.5)*.78;
   shards=max(shards,crystal(q)*smoothstep(.17,.49,seed));
   snow=max(snow,feather(.0,.19,length(q)));
  }
  float spine=ridge(y,.24);
  value=feather(.73,1.09,w)*(.13*line+shards*1.31+snow+.23*spine);
  col=tint*(.44+shards*.86)+vec3(.37)*shards+snow;
  if(flying){float icicle=crystal(p/vec2(h*2.4,h));col+=vec3(icicle);value+=icicle;}
 }else if(family==SLIME || family==ACID || family==BLOOD){
  bool gel=family==SLIME;
  bool acid=family==ACID;
  float speed=gel?1.15:acid?3.4:2.64;
  float scroll=x-t*speed;
  float swing=sin(scroll*3.2+entropy*12.)*(gel?.27:.14);
  float goo=mist(vec2(scroll*1.7,y*1.22));
  float bulb=sin(scroll*6.8+goo*4.)*.5+.5;
  float thread=abs(y-swing+sw*.41);
  float dist=thread-(gel?.29+.49*bulb:acid?.35+.51*goo:.18+.34*field);
  float split=abs(abs(y+sw*.65)-.71)-.07-.12*bulb;
  if(!gel && fan)dist=min(dist,split);
  float surface=feather(-.04,.04,dist);
  vec3 bubble=cells(vec2(scroll*(gel?2.6:6.8),p.y*(gel?2.9:6.4)),acid?.87:.61,t*(acid?2.3:.66));
  float spec=ridge(dist+.094,.066)*smoothstep(.0,.46,-y)+.77*bubble.z;
  if(acid){
   float foam=bubble.y*.9+bubble.z+ridge(goo-.54,.046);
   col=tint*(.51+goo*.61+foam*.62)+vec3(.63,.59,.08)*foam;
   value=surface*.76+feather(.81,1.19,w)*(foam*.8+.24*field);
  }else if(gel){
   float bead=feather(.76,1.,length(vec2(sin(scroll*2.4)*2.8,y-swing)));
   col=tint*(.38+.67*goo)+vec3(.53,.98,.68)*(spec*.71+bubble.z*.9+bubble.y*.26);
   value=max(surface*.94,bead*.84)+bubble.x*.5*feather(.78,1.12,w);
  }else{
   float specks=step(.57,goo)*feather(.76,1.12,w)*bubble.x;
   col=tint*(.45+.55*field)+vec3(.42,.12,.09)*spec;
   value=surface*.96+specks+.83*step(.63,goo)*feather(.71,1.06,w);
  }
  if(flying){col+=vec3(.48)*ridge(head-.78,.1);value+=endcap;}
 }else if(family==SMOKE){
  float curls=0.;
  for(int i=0;i<5;i++){
   float age=fract(t*.43+float(i)*.2);
   float dx=(u-age)*len;
   float puff=length(vec2(dx/(.35+.27*age),y+.37*sin(8.*age+t+float(i))));
   curls=max(curls,feather(.06,1.18,puff-.86*sw));
  }
  col=mix(vec3(.045,.057,.081),tint,.19+.62*field+.24*sw);
  value=(curls*.76+.28*line)*(.72+.38*field);
 }else if(family==CHARM){
  float ribbon=0.;
  float motifs=0.;
  for(int i=0;i<3;i++){
   float j=float(i)-1.;
   float strand=j*(fan?.62:.49)+sin(3.7*x-t*5.+j*3.)*.22;
   float dy=y-strand;
   ribbon+=ridge(dy,.072)*.78+ridge(dy,.31)*.19;
   vec2 q=vec2(fract(x*1.3-t*1.17+j*.26)-.5,dy*h*1.30);
   motifs=max(motifs,heart(q/(.093+.064*h)));
  }
  float stamp=flying?heart(p/h):0.;
  col=mix(tint,tint*1.15+vec3(.74,.53,.56),sat(ribbon+.65*motifs+stamp));
  value=ribbon+motifs+stamp;
 }else if(family==HOLY){
  float rays=0.;
  for(int i=-3;i<=3;i++){
   float j=float(i);
   float ray=y-j*.28;
   float glint=spark(vec2(fract(x*.81-t*(1.33+.14*j)+.35*j)-.5,ray*h)*4.6);
   rays+=ridge(ray,.068)*(.62+.33*cos(x*7.-t*8.+j))+glint;
  }
  col=tint*(.73+rays)+vec3(.48)*rays;
  value=rays+line*.33;
 }else if(family==VOID){
  float knot=.38*sin(x*4.-t*6.);
  float spiral=abs(y+sw*.52)-(.34+.26*sin(x*3.8-t*5.5));
  float lip=ridge(spiral,.18)+ridge(abs(y-knot)-.6,.10)*.74;
  float core=feather(.17,.77,abs(y+sw*.5));
  col=mix(vec3(.014,.005,.042),tint*1.28,sat(.13*field+lip))+vec3(.36)*pow(sat(lip),3.);
  value=core+lip+.28*feather(.55,1.2,w);
 }else{
  float strands=0.;
  for(int i=-2;i<=2;i++){
   float k=float(i);
   float arc=arc_noise(u,k+floor(t*7.)*17.)+.16*sin(u*11.+t*4.+k);
   float delta=y-arc-k*.39;
   strands+=ridge(delta,.059)+.27*ridge(delta,.24);
  }
  col=tint*(.82+strands*.56)+vec3(.68)*strands;
  value=strands+.16*line;
 }
 float clip=fan?feather(-.16,.15,tip+.18*y*y+.34*sw):edge;
 value=value*run*clip*tail;
 if(flying && family!=FROST && family!=CHARM){
  value=max(value,endcap);
  if(family==HOLY || family==MAGIC)col+=vec3(.78)*endcap;
 }
 return vec4(col,value);
}

// Radial materials use a local front instead of a colorized identical ring.
// A shaped sample travels with the relevant advancing, falling or orbiting wave.
vec4 field_effect(vec2 p,vec3 tint){
 float t=seconds;
 float r=length(p);
 float a=atan(p.y,p.x+.0001);
 vec2 dir=p/max(.0001,r);
 float life=form==BOMB?sat((phase-.19)*1.235):phase;
 bool hit=form==MISSILE;
 bool spreading=form==EXPLODE || form==BOMB || form==ROCKET || hit || form==SPLATTER;
 
 float speed=1.;
 if(family==SLIME)speed=.53;
 if(family==FROST)speed=.71;
 if(family==BLOOD)speed=1.36;
 if(family==ACID)speed=1.27;
 if(family==HOLY)speed=1.12;
 if(family==SMOKE)speed=.58;
 float beat=t*speed;
 float swell=spreading?1.-pow(1.-sat(life*3.75*speed),3.):smoothstep(0.,.14,t);
 float edgeR=radius*(.09+.91*swell);
 if(form==NOVA)edgeR=radius*(.045+.955*(1.-pow(1.-life,1.65+speed*1.15)));
 if(form==SHIELD)edgeR=radius*(.87+.024*cos(beat*3.));
 if(form==BURN)edgeR=radius*(.72+.051*sin(beat*5.));
 if(form==POOL)edgeR=radius*(.16+.84*smoothstep(.0,.58,life));
 if(form==BURST)edgeR=radius*(.12+.88*(1.-pow(1.-sat(life*1.55),4.)));
 if(form==ROCKET){
  p.x=(p.x-.15*swell)*1.08;
  p.y*=1.24;
 }
 if(hit)p=(p-vec2(.15*swell,0.))*vec2(1.18,1.64);
 if(form==BURN)p=turn(.27*sin(beat*2.+r*5.))*p+vec2(.036*sin(beat*4.),.07*beat/(1.+beat));
 if(form==POOL){
  p.y*=1.16;
  p+=vec2(.17*sin(p.y*4.),.12*cos(p.x*7.))*.62;
 }
 r=length(p);
 float q=r/max(.038,edgeR);
 vec2 flow=p-dir*min(.8*r,.33*beat)+vec2(.19,-.13)*beat;
 float f=mist(flow*2.)-.5;
 float d=r-edgeR;
 float wobble=.072*sin(7.*a-beat*2.)+.036*sin(17.*a+beat)+f*.42;
 float splash=pow(sat(.5+.5*cos(21.*a+2.*sin(9.*a+entropy*14.)+1.3*f)),5.);
 float sectors=9.+mod(float(family)*5.,13.);
 float prongs=pow(sat(.5+.5*cos(sectors*a+1.45*sin(3.*a)+f*1.62+float(family))),4.);
 float coarse=mist(p*3.1-vec2(0.,beat*.67));
 float scatter=smoothstep(.30,.58,coarse);
 float dome=feather(.04,1.07,q);
 float ring=feather(.07,.23,abs(d));
 float mask=feather(.67,1.02,q+wobble*.52);
 float plume=0.;
 float accent=0.;
 float points=0.;
 vec3 col=tint;
 float alpha=0.;
 // Every sprinkle takes its own material shape, including crystal splinters,
 // oily beads and tiny spell sigils. Movement is relative to its origin.
 if(form==SPARKLE || form==BUBBLING || form==GLOW){
  float freq=form==SPARKLE?3.5:form==BUBBLING?3.95:2.35;
  vec2 uv=(form==GLOW?turn(beat*.25)*p:p)*freq;
  if(form==SPARKLE)uv+=vec2(.21*sin(t*2.+p.y*3.),beat*.98);
  vec2 cell=floor(uv);
  float rand=hash(dot(cell,vec2(41.,23.)));
  vec2 z=fract(uv)-.5+.56*(vec2(rand,hash(rand*88.))-.5);
  float cycle=fract(rand*12.+beat*(.43+.28*rand));
  float pulse=sin(PI*cycle);
  vec2 glyph=z/(.12+.26*pulse);
  float rr=length(glyph);
  if(family==CHARM)points=heart(glyph);
  if(family==WATER)points=.25*feather(.76,1.,rr)+.8*ridge(rr-.8,.16)+feather(.13,.38,length(glyph+.31));
  if(family==FROST)points=crystal(turn(rand*PI+beat)*glyph*vec2(.82,2.))+spark(z*4.)*.52;
  if(family==HOLY)points=spark(glyph*.75)*1.42;
  if(family==BLOOD)points=feather(.79,1.,length(glyph*vec2(1.58+.41*glyph.y,1.)));
  if(family==VOID)points=ridge(rr-.76,.21)*(.55+.45*cos(atan(z.y,z.x+.0001)+beat*4.));
  if(family==SMOKE)points=feather(.06,1.2,rr+f)*.74;
  if(family==SLIME)points=feather(.65,.93,rr)+.47*feather(.0,.26,length(glyph+.32));
  if(family==ACID)points=ridge(rr-.71,.14)+ridge(rr-.39,.12)*.63;
  if(family==MAGIC)points=ridge(abs(glyph.x)+abs(glyph.y)-.74,.17)+spark(z*5.);
  points*=pulse*feather(.68,1.23,q);
  if(form==SPARKLE){
   vec3 lit=tint*(.72+points*.91)+vec3(.34)*sq(points);
   if(family==BLOOD)lit=tint*(.69+.34*points);
   return vec4(lit,points*1.36+.09*dome);
  }
 }
 if(family==WATER){
  // Incoming and outgoing waves cross. Foam collects at the lip and on
  // isolated breakers. High frequency details drift with the water.
  float z=q+wobble*.41;
  float swell_w=sin(18.*r-6.2*beat+f*4.3);
  float lip=ridge(z-.83-.052*swell_w,.075);
  float ripple=ridge(z-.98*fract(.82*beat+.15*f),.036);
  float foam=lip*.82+ridge(swell_w-.74,.15)*smoothstep(.34,.92,z);
  vec4 water=surface_water(vec2(r+f*.19,p.y-.14*beat),lip*.64+ripple,foam,tint,1.);
  col=water.rgb;
  alpha=water.a*feather(.80,1.02,z)+ripple*.33;
  if(form==NOVA || form==SHIELD){
   float crest=d+wobble*(form==NOVA?.61:.21);
   float roll=feather(.015,.30,abs(crest+.09));
   float foam_lip=ridge(crest,.073)+.59*ridge(crest+.21+.064*swell_w,.043);
   col=mix(col,vec3(.88,.98,1.),sat(.83*foam_lip+.38*smoothstep(.16,.32,f)));
   alpha=roll*.85+foam_lip;
  }
  if(form==BURN){
   // Sustained upwelling: successive surges roll over the same spring.
   float jet=feather(.09,.56,r+f*.24);
   float rip=ridge(fract(2.31*r-1.34*t+.19*f)-.5,.13)*dome;
   col=mix(col,vec3(.74,.98,1.),sat(jet*(.71+f)+rip*.72));
   alpha+=.72*jet+.64*rip;
  }
  if(form==GLOW)accent=.53*ridge(swell_w-.23,.24)*dome;
  if(form==BURST)plume=prongs*feather(.62,1.25,z)+lip*.32;
 }else if(family==FROST){
  float shard=0.;
  float light=0.;
  for(int i=0;i<3;i++){
   float count=12.+float(i)*7.;
   float theta=a+float(i)*.49;
   float s=floor(theta*count/TAU+.5);
   float v=hash(mod(s,count)+float(i)*53.);
   float phi=s*TAU/count-float(i)*.49+.028*sin(v*16.);
   vec2 local=turn(-phi)*p;
   float blade=edgeR*(.70+.44*v)*(1.-float(i)*.18);
   if(form==NOVA || form==SHIELD)local.x-=edgeR*.78;
   float axial=(form==NOVA || form==SHIELD)?.31+.17*v:blade;
   float strength=crystal(vec2(local.x/max(.03,axial)*2.-.81,local.y/(.042+.118*v)));
   if(strength>shard){shard=strength;light=.66+.41*cos(phi-.8)+.24*v;}
  }
  float vein=ridge(mist(p*2.21)-.55,.026)*feather(.62,1.,q);
  col=tint*(.26+shard*light)+vec3(.62)*pow(sat(shard),3.)+.51*vein;
  alpha=shard*1.66+.19*dome+vein*.65;
  if(form==NOVA || form==SHIELD)alpha=shard*1.61+ring*.32;
  if(form==GLOW)accent=vein*.89;
  if(form==BURST)plume=shard;
 }else if(family==SLIME || family==ACID){
  bool gel=family==SLIME;
  float visc=gel?.18:.086;
  float z=q+visc*sin((gel?5.:14.)*a+beat)+f*(gel?.52:.28);
  vec3 sphere=cells(p*(gel?2.82:6.)+vec2(-.15,.22)*beat,gel?.63:.91,beat*(gel?.54:1.62));
  float rim=ridge(z-.74,gel?.087:.037);
  float bead=sphere.x*.29+sphere.y*.41+sphere.z;
  float glare=ridge(z-.63,.061)*sat(-dir.y-dir.x);
  float fizz=ridge(f+.07,.045);
  col=tint*(.46+.83*(f+.46)+rim*.61);
  if(gel)col+=vec3(.61,1.,.83)*(.52*glare+.84*bead);
  else col+=vec3(.79,.86,.16)*(.51*bead+.54*fizz+.38*rim);
  alpha=feather(.69,.85,z)*(.85+bead*.29);
  if(!gel)alpha+=.44*feather(.66,1.08,z)*fizz;
  if(form==NOVA || form==SHIELD)alpha=feather(.041,gel?.20:.12,abs(d+wobble*(gel?.64:.36)))+bead*ring;
  if(form==GLOW)accent=(gel?bead:fizz)*dome;
  if(form==BURST)plume=bead*.96+rim*.48;
 }else if(family==BLOOD){
  float z=q-.34*f;
  float stain=feather(.46,.54,z-.29*splash);
  vec3 drops=cells(p*5.4,.55,.45);
  float rim=ridge(z-.46-.29*splash,.047);
  col=tint*(.55+.58*f+.33*rim)+vec3(.39,.19,.16)*(drops.z+rim*.32);
  alpha=max(stain,.95*drops.x*feather(.55,1.14,z));
  if(form==NOVA || form==SHIELD)alpha=feather(.03,.15,abs(d+.34*wobble-.17*splash))+drops.x*ring;
  if(form==BURST)plume=splash+.9*drops.x;
  if(form==GLOW)accent=rim*.49;
 }else if(family==SMOKE){
  float density=0.;
  vec2 center=p+vec2(-.11,.06)*t;
  for(int i=0;i<5;i++){
   float s=float(i);
   vec2 v=turn(s*2.4+beat*.57)*center;
   float roll=length(v-vec2(.34*edgeR,0.));
   density+=feather(.09,.64,roll/edgeR-f*.68)*.37;
  }
  float shade=mist(flow*2.+vec2(.07,.09));
  col=mix(vec3(.04,.052,.074),tint,sat(.41+(f+.5-shade)*2.7+.42*f));
  alpha=sat(density+.19*dome)*(.72+.55*f);
  if(form==NOVA || form==SHIELD)alpha=feather(.06,.39,abs(d+wobble*.68))*(.74+f*.87);
  if(form==GLOW)accent=.29*density;
  if(form==BURST)plume=.68*feather(.29,.89,abs(q+f-.56));
 }else if(family==VOID){
  float z=q+.18*mist(turn(-q*4.-beat)*p*2.)+.071*sin(3.*a-q*6.+beat*2.);
  float spiral=pow(sat(.5+.5*cos(a*4.+q*12.+beat*3.+f*5.)),3.);
  float rim=ridge(z-.72,.16);
  float wisp=spiral*ridge(z-.86,.45);
  col=mix(vec3(.012,.002,.041),tint,sat(rim+wisp*.79))+.46*pow(rim,4.);
  alpha=feather(.55,1.11,z)+wisp*.48;
  if(form==NOVA || form==SHIELD){
   float band=ridge(d+f*.21,.21);
   col=mix(vec3(.018,.013,.052),tint*1.64,spiral*band+ridge(d+f*.21,.052));
   alpha=band+wisp*.4*ring;
  }
  if(form==BURST)plume=spiral;
  if(form==GLOW)accent=spiral*dome;
 }else if(family==CHARM){
  float flower=.48+.28*abs(sin(3.*a+beat*.92));
  float silk=ridge(q-flower,.056)+ridge(q-.81*flower,.029);
  float medallion=heart(p/max(.02,edgeR*.33));
  float petals=0.;
  for(int i=0;i<7;i++){
   vec2 z=turn(float(i)*TAU/7.+beat*.48)*p;
   petals+=heart((z-vec2(0.,-.92*edgeR))/.116);
  }
  col=tint*(.69+silk+.44*petals)+vec3(.73,.51,.63)*(silk+.53*petals+medallion*.61);
  alpha=silk+.29*dome+.82*medallion+petals;
  if(form==NOVA || form==SHIELD){
   float braid=ridge(d+.075*sin(7.*a+beat*3.),.035)+ridge(d-.075*sin(7.*a+beat*3.),.035);
   col+=tint*braid+vec3(.44)*petals;
   alpha=braid+.25*ring+petals;
  }
  if(form==BURST)plume=petals+silk;
  if(form==GLOW)accent=medallion*.72;
 }else if(family==HOLY){
  float spokes=pow(abs(cos(a*12.+beat*.37)),24.)*ridge(q-.62,.44);
  float rim=ridge(q-.68,.027)+ridge(q-.83,.015);
  float crosslight=spark(p*2.82);
  float disc=ridge(q-.74,.056)*step(.44,cos(a*36.+beat));
  col=tint*(.87+.42*spokes)+vec3(.76,.74,.63)*(spokes+rim+crosslight+disc);
  alpha=spokes+rim+crosslight+disc+.23*dome;
  if(form==NOVA || form==SHIELD)alpha=ridge(d,.028)+ridge(d+.128,.023)+spokes*ring+ring*.22;
  if(form==BURST)plume=spokes;
  if(form==GLOW)accent=crosslight+spokes*.32;
 }else{
  float arcs=0.;
  float sigil=0.;
  for(int i=0;i<3;i++){
   float k=float(i);
   float saw=arc_noise(fract(a/TAU+.5),k*42.+floor(beat*7.));
   arcs+=ridge(q-.42-k*.18-saw,.037);
   sigil+=ridge(abs(cos(a*3.+beat*.57+k*1.05))*r-.51*edgeR,.016);
  }
  sigil*=feather(.81,.95,q);
  col=tint*(.65+.74*arcs)+vec3(.74,.56,1.)*(arcs+sigil);
  alpha=arcs+sigil*.8+.23*dome;
  if(form==NOVA || form==SHIELD)alpha=ridge(d+arc_noise(fract(a/TAU+.5),floor(beat*7.)),.052)+ridge(d+.08,.024)+.23*ring;
  if(form==BURST)plume=sigil;
  if(form==GLOW)accent=arcs*.39;
 }
 if(form==GLOW){
  float aura=pow(dome,1.36)*(.69+.14*sin(beat*3.2));
  col=mix(tint,col,.45)+tint*accent+vec3(.46)*points;
  alpha=alpha*.29+aura+accent*.51+points*.56;
 }else if(form==BUBBLING){
  alpha=alpha*.56+points+.15*dome;
  col+=points*(tint*.71+.24);
 }else if(form==POOL){
  float lip=ridge(q-.79-wobble*.54,.043);
  col=mix(col,tint*(.63+.53*f),.33)+lip*tint*.83;
  alpha=(.40+.52*alpha+.34*lip)*feather(.78,.86,q-wobble*.54);
 }else if(form==BURST){
  float spokes=prongs;
  if(family==WATER)spokes=pow(sat(.5+.5*sin(a*9.+q*4.7+f*4.3)),3.)*scatter;
  if(family==SMOKE)spokes=coarse*feather(.42,.89,q)*.41;
  if(family==FROST)spokes*=.21;
  if(family==SLIME)spokes=feather(.52,.92,q-.37*prongs)*(.37+.43*f);
  if(family==CHARM || family==MAGIC)spokes*=.26;
  if(family==BLOOD)spokes=splash*scatter;
  alpha=(.51*alpha+spokes*.83+.75*plume)*feather(.65,1.15,q+f*.53);
  col+=tint*spokes*.64;
 }else if(form==SPLATTER){
  vec3 drops=cells(p*4.3,.63,.56);
  float stain=feather(.33,.42,q-.32*splash-f*.37);
  alpha=max(stain*(.38+.65*alpha),drops.x*feather(.63,1.18,q));
  col+=tint*(.53*drops.z+.33*splash);
 }else if(form==BOMB){
  float fuse=ridge(r-.18-.045*sin(t*18.),.023)+spark(p*6.);
  float debris=prongs*ridge(q-.97-f*.48,.13)*scatter;
  if(family==SMOKE || family==SLIME || family==WATER)debris=feather(.67,1.33,q)*smoothstep(.50,.74,coarse)*.62;
  col+=tint*(fuse+debris);
  alpha=mix(fuse,alpha*mask+debris, smoothstep(.17,.26,phase));
 }else if(form==SHIELD){
  float shine=pow(sat(.5+.5*cos(a-t*2.)),14.)*ring;
  col+=tint*(shine+.17*ring);
  alpha+=.63*shine+.14*ring;
 }else if(hit){
  alpha*=feather(.46,1.16,q)*(1.-.76*life);
  col+=tint*feather(.0,.28,life);
 }else if(form==ROCKET || form==EXPLODE){
  if(form==ROCKET){
   float trail=feather(.0,1.75,-p.x)*step(p.x,0.)*ridge(p.y+f*.18,.21)*feather(.0,.42,life);
   alpha+=trail;
   col+=tint*.38*trail;
  }
  float shock=ridge(d-f*.29,.041)*feather(.18,.51,life);
  alpha+=shock*.63;
  col+=tint*shock;
 }else if(form==BURN){
  alpha*=feather(.6,1.4,q);
  col+=tint*.27*mist(flow*3.2);
 }
 return vec4(col,alpha);
}
"""
