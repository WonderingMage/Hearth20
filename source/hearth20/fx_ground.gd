extends Node2D
## Bounded, event-local material pass. No screen reads, map data or independent clock.
const Elements=preload("res://hearth20/fx_elements.gd")
const CODE := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D turbulence : repeat_enable,filter_linear;
uniform vec4 dye : source_color;
uniform vec2 extent;
uniform vec2 endpoint;
uniform float seconds;
uniform float phase;
uniform float reach;
uniform float entropy;
uniform float opacity;
uniform float radius;
uniform int family;
uniform int form;
uniform float front;
const int BEAM=1;
const int BREATH=2;
const int SPARKLE=3;
const int MISSILE=4;
const int BUBBLING=5;
const int NOVA=6;
const int BOMB=7;
const int BURST=8;
const int SHIELD=9;
const int GLOW=10;
const int POOL=11;
const int SPLATTER=12;
const int BURN=13;
const int EXPLODE=14;
const int ROCKET=15;
uniform bool flying;
uniform bool erupting;
uniform float progress;
float sat(float x){return clamp(x,0.,1.);}
float hash(float p){return fract(sin(p*48.41+entropy*16.3)*43758.5453);}
float n(vec2 p){return texture(turbulence,p*.029+entropy).r;}
float mist(vec2 p){
 vec2 q=vec2(n(p*.69),n(p*.68+3.1))-.5;
 return n(p+q*.48)*.64+n(p*2.14-q*.6)*.26+n(p*5.7)*.1;
}
float ridge(float d,float w){return 1.-smoothstep(w*.28,w,abs(d));}
float feather(float a,float b,float x){return 1.-smoothstep(a,b,x);}
mat2 turn(float a){return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));}
float arc_noise(float u,float k){
 float a=u*6.+k;float b=u*18.+k*2.;float c=u*43.+k*5.;
 return (mix(hash(floor(a)),hash(floor(a)+1.),fract(a))-.5)*.30
      + (mix(hash(floor(b)),hash(floor(b)+1.),fract(b))-.5)*.14
      + (mix(hash(floor(c)),hash(floor(c)+1.),fract(c))-.5)*.064;
}
void fragment(){
 vec2 p=UV*extent-endpoint;
 float t=seconds;
 float life=sat(phase);
 float growth=erupting?1.-pow(1.-sat(phase*3.8),3.):smoothstep(0.,.16,t);
 float r=length(p);
 float a=atan(p.y,p.x+.000001);
 vec2 d=p/max(.001,r);
 vec2 wind=vec2(.28,-.16)*t;
 float field=mist(p*1.65-wind);
 float f=field-.5;
 if(form==BOMB)growth=smoothstep(.19,.38,life);
 if(form==NOVA)growth=front;
 if(form==POOL)growth=smoothstep(0.,.48,life);
 float rim=radius*(.08+.92*growth);
 float core=feather(.05,radius*1.25,r);
 vec3 tint=dye.rgb;
 vec3 col=tint;
 float alpha=0.;
 float u=clamp(1.+p.x/max(.0001,reach),0.,1.);
 float inside=smoothstep(-.12,.04,p.x+reach)*feather(0.,.24,p.x);
 if(family!=FIRE && (flying || form==BREATH || (form==BEAM && family!=MAGIC))){
  vec4 stream_sample=stream(p,tint);
  col=stream_sample.rgb;
  alpha=stream_sample.a;
 }else if(family!=FIRE && form!=BEAM){
  vec4 response=field_effect(p,tint);
  col=response.rgb;
  alpha=response.a;
 }else if(flying && form==MISSILE){
  // A coherent dart. All distances behind the tip are measured in map cells.
  float z=max(0.,-p.x);
  float tail=min(1.72,reach*progress);
  float bend=.055*sin(z*8.-t*20.)*smoothstep(.0,.8,z);
  float jitter=mist(vec2(p.x*2.7-t*3.,p.y*6.8))-.5;
  float width=.044+.126*exp(-z*1.55);
  float center=abs(p.y-bend-jitter*(.06+.17*z));
  float plume=feather(.0,tail+.01,z)*exp(-center/width)*feather(-.05,.075,p.x);
  float point=length(vec2(p.x*(p.x>0.?1.45:.58),p.y));
  float dart=feather(.02,.185,point);
  float sparks=ridge(center-.13-jitter*.24,.025)*smoothstep(.0,.42,z)*feather(.34,tail+.5,z);
  float energy=plume+dart+sparks*.75;
  col=mix(tint*.84,tint*1.34+vec3(.2,.11,.04),sat(energy*2.));
  col=mix(col,vec3(1.,.98,.88),smoothstep(.4,1.07,energy));
  alpha=sat(energy*2.8+.47*exp(-r*5.))*smoothstep(-tail-.07,-tail+.03,p.x);
 }else if(flying){
  // A hot bow and a turbulent, tapering wake aligned with the actual cast.
  float behind=max(0.,-p.x);
  float tail=min(2.8,reach*progress);
  float w=(.25+.18*behind)*(.32+.68*feather(.0,tail+.1,behind));
  float smoke=mist(vec2(p.x*1.18-t*3.5,p.y*2.7));
  float body=length(vec2(max(0.,p.x),p.y+f*.13))/w;
  float fuel=(1.-body*.69+(smoke-.5)*1.65)*feather(.0,tail+.03,behind);
  float hot=feather(.03,.28,r+f*.07);
  col=mix(tint*.42,tint*1.32+.08,smoothstep(.05,.63,fuel));
  col=mix(col,vec3(1.,.96,.75),sat(hot+smoothstep(.65,1.1,fuel)));
  alpha=sat(fuel*1.75+hot+exp(-r*3.)*.48)*smoothstep(-tail-.1,-tail+.08,p.x);
 }else if(form==MISSILE){
  // Brief directional strike, ejected sparks, then a cooling impact mark.
  float kick=1.-pow(1.-sat(life*5.),3.);
  vec2 hit=(p-vec2(.13*kick,0.))*vec2(.9,1.25);
  float dist=length(hit);
  float x=dist/(.13+.44*kick);
  float spines=pow(.5+.5*cos(a*13.+2.*sin(a*5.)+field),9.);
  float jet=spines*feather(.16,1.18,x)*feather(.06,.46,life);
  float ember=feather(.14,.74,x+f*.83+life*.44);
  float flash=feather(.08,.29,life)*feather(.0,1.26,x);
  float shock=ridge(x-.9-f*.28,.06)*feather(.02,.28,life);
  col=mix(tint*(.74+field*.84),vec3(1.,.95,.78),sat(flash+jet+shock+ember*(1.-life)*.76));
  alpha=sat(ember+jet+shock+flash+.32*exp(-dist*3.)*(1.-life));
 }else if(form==BEAM && family!=10){
  // Constant-width channel, independent of length. Only magic forks.
  float hot=ridge(p.y+f*.045,.061);
  float stream=mist(vec2(p.x*.92-t*4.,p.y*5.));
  float fringe=exp(-abs(p.y)*10.)*(.48+stream);
  col=mix(tint*(.83+stream*.57),vec3(1.,.96,.84),hot);
  alpha=inside*sat(hot+fringe+feather(.0,.17,r));
 }else if(form==BEAM){
  // Beam: a seeded, piecewise-linear leader with shorter branching strokes.
  float clock=floor(t*8.);
  float k=clock*7.+entropy*97.;
  float y=arc_noise(u,k)*sin(PI*u);
  float dist=abs(p.y-y);
  float forks=0.;
  for(int i=0;i<4;i++){
   float x=.13+float(i)*.19;
   float s=(u-x)/.23;
   float origin=arc_noise(x,k)*sin(PI*x);
   float branch=origin+(float(i%2)*2.-1.)*s*(.25+.24*hash(k+float(i)))+arc_noise(s,k+float(i)+15.)*.46*s;
   forks+=ridge(p.y-branch,.025)*feather(.0,1.,s)*step(0.,s);
  }
  float bolt=ridge(dist,.036)+forks*.78;
  float halo=exp(-dist*7.)*(.48+.32*field);
  col=mix(tint*1.13,vec3(1.),sat(bolt+halo*.35));
  alpha=inside*sat(bolt+halo+feather(0.,.24,r));
 }else if(form==BREATH){
  // Diverging hot gas, advected from source to tip.
  float width=.055+u*.98;
  float nose=feather(front-.085,front+.055,u+f*.11);
  float throat=smoothstep(0.,.16,u+life*1.4);
  inside*=nose*throat;
  vec2 q=vec2(p.x-t*3.6,p.y/width);
  float gas=mist(q*1.55+vec2(.4*sin(t-u*6.),0.));
  float heat=1.-abs(p.y/width)+1.48*(gas-.53)-u*.095;
  col=mix(tint*.22,tint*1.28,smoothstep(-.05,.68,heat));
  col=mix(col,vec3(1.,.95,.68),smoothstep(.64,1.08,heat));
  alpha=smoothstep(-.1,.47,heat)*inside*feather(-.35,.28,p.x+f*.75);
 }else if(form==SPARKLE){
  // A loose field of four-point glints with independent rise and decay.
  vec2 drift=p+vec2(.07*sin(t*1.7+p.y*5.),t*.28);
  vec2 cell=floor(drift*3.4);
  float id=cell.x+cell.y*93.;
  vec2 star=fract(drift*3.4)-.5+vec2(hash(id),hash(id+11.))*.36-.18;
  float shimmer=pow(.5+.5*cos(hash(id+52.)*TAU+t*4.),2.);
  vec2 arm=abs(star)/(.31+shimmer*.81);
  float point=exp(-length(arm)*9.)+.82*exp(-min(arm.x,arm.y)*56.-max(arm.x,arm.y)*5.);
  col=mix(tint,vec3(1.),sat(point*2.));
  alpha=(point*4.*shimmer+.16*field)*feather(.62,1.29,r);
 }else if(form==GLOW){
  float pulse=.88+.12*sin(t*3.6);
  col=tint*(.9+.5*core)+vec3(.27)*pow(core,3.);
  alpha=pow(core,1.6)*pulse*(.68+.29*field);
 }else if(family==0){
  // Convective roll-up. The detonation front outruns the coal bed.
  float v=erupting?life:fract(t*.48);
  float rad=max(.15,rim);
  vec2 flow=vec2(n(p*1.4+wind),n(p*1.4+5.-wind))-.5;
  vec2 drift=d*min(.53*r,erupting?.72*growth:.31)+vec2(-.24,.61)*t;
  vec2 q=turn(.26*sin(r*4.-t*2.))*(p+flow*.45-drift);
  float billow=mist(q*2.05+vec2(0.,-.64*t));
  float distortion=.25*sin(3.*a+t)*r+.17*cos(7.*a-2.*t)*r;
  float edgeR=length(p+flow*.69)+distortion*.53;
  float heat=.78-edgeR/rad+(billow-.48)*2.47+f*.51;
  if(erupting)heat+=.28*ridge(r/rad-.72,.32)-smoothstep(.15,.76,form==BOMB?max(0.,v-.2):v)*1.04;
  else heat+=.12*sin(a*6.+t*4.+field*11.);
  vec3 ash=mix(vec3(.075,.044,.039),vec3(.35,.28,.21),field);
  vec3 flame=mix(tint*vec3(.78,.29,.18),tint*vec3(1.6,1.28,.55),smoothstep(-.02,.52,heat));
  flame=mix(flame,vec3(1.,.92,.56),smoothstep(.46,.87,heat));
  flame=mix(flame,vec3(1.,.995,.94),smoothstep(.87,1.21,heat));
  col=mix(ash,flame,smoothstep(-.12,.18,heat));
  float smoke=smoothstep(.32,.73,field)*feather(rad*.63,rad*1.34,edgeR)*.72;
  alpha=max(smoke,smoothstep(-.12,.21,heat)*feather(.56,1.30,edgeR/rad));
  float shock_front=(erupting?1.:0.)*ridge(r-(rad*1.08+f*.48),.052)*feather(.13,.41,life);
  col+=vec3(1.,.63,.14)*shock_front;alpha+=shock_front*.82;
 }
 if(family==FIRE){
 if(!flying && form==NOVA){
  float wave=radius*front;
  vec2 convection=turn(.21*sin(3.*a+t*2.+r*5.))*p-d*min(.55*r,t*.34);
  float tongues=mist(convection*2.7+vec2(.18*t,.72*t));
  float delta=r-wave+.22*f+.33*(tongues-.5)*front;
  float lip=ridge(delta,.105+.04*front);
  float wake=feather(.015,.40,abs(delta+.12))*smoothstep(.22,.65,tongues);
  float flare=feather(.0,.20,life)*feather(.0,.45,r);
  float fringe=lip*.82+wake*.88;
  float ring=feather(.06,.44,abs(r-wave));
  if(family==0){
   float heat=sat(.76*lip+.31*ring+1.27*(tongues-.49)*ring+.62*wake+flare);
   heat*=.72+.28*smoothstep(.28,.67,field);
   col=mix(tint*vec3(.72,.26,.1),tint*vec3(1.5,1.28,.62),smoothstep(.12,.76,heat));
   col=mix(col,vec3(1.,.96,.74),smoothstep(.71,1.,heat));
   alpha=smoothstep(.035,.39,heat)*(.62+.38*ring);
  }
 }else if(form==BOMB){
  // A primed charge ruptures late and vents fragments in short spokes.
  float thrown=sat((life-.18)*2.7);
  float blast_r=radius*(.92+.28*thrown)*(1.-pow(1.-thrown,3.));
  float debris=ridge(r-blast_r-.58*f,.122)*smoothstep(.46,.82,sin(a*17.+sin(a*6.)))*smoothstep(.27,.59,field);
  debris*=smoothstep(.18,.26,life)*feather(.46,.71,life);
  float warning=ridge(r-.22-.028*sin(t*19.),.035)+feather(.0,.17,r);
  float flash=feather(.21,.36,life)*smoothstep(.16,.22,life)*feather(.0,1.,r);
  col+=vec3(1.,.83,.6)*(warning*feather(.16,.23,life)+flash);
  alpha=alpha*smoothstep(.18,.28,life)*feather(.54,1.12,r/max(.05,blast_r))+warning*feather(.16,.23,life)+flash+debris;
  col+=tint*debris+vec3(.38)*debris;
 }else if(form==BURST){
  float ray=pow(sat(.5+.5*sin(a*17.+2.*sin(6.*a)+f*.94)),8.);
  float spray=ray*feather(.0,1.,r/max(.05,rim))*smoothstep(.0,.18,r);
  col+=tint*1.45*spray;
  alpha=alpha*feather(.34,.95,r/radius)+spray*1.36;
 }else if(form==SHIELD){
  float band=ridge(r-radius*.9,.03);
  float shine=pow(sat(.5+.5*cos(a-t*2.)),12.)*ridge(r-radius*.88,.14);
  alpha=alpha*smoothstep(.53,.83,r/radius)*feather(.91,1.04,r/radius)+band+.73*shine;
  col+=tint*band+vec3(.95)*shine;
 }else if(form==POOL || form==BUBBLING){
  float puddle=r/max(.02,rim)+f*.49+.06*sin(a*5.);
  float lip=ridge(puddle-.79,.032);
  alpha=(.45+alpha*.58+lip*.29)*feather(.78,.84,puddle);
  col=mix(tint*.63,col,.69)+tint*.42*lip;
  if(form==BUBBLING){
   vec2 cells=p*2.92+vec2(.17*sin(t+3.*p.y),t*.17);
   float off=hash(dot(floor(cells),vec2(19.,67.)));
   float cycle=fract(.82*t+off);
   vec2 spot=fract(cells)-.5;
   float bubble=ridge(length(spot)-.35*sqrt(cycle),.060);
   float glint=feather(.0,.09,length(spot+.15*sqrt(cycle)));
   float foam=(.52*bubble+glint)*feather(.82,1.,cycle)*feather(.7,.88,puddle);
   col+=tint*foam+vec3(.42)*foam;
   alpha+=foam;
  }else{
   float ripple=ridge(puddle-.73*fract(.69*t),.024)*feather(.58,.83,puddle);
   col=mix(tint*(.58+.27*field),col,.39)+tint*ripple*.32;
  }
 }else if(form==BURN && family!=0 && family!=8){
  float column=mist(p*2.66+vec2(.09*t,t*1.17));
  float hot=feather(.14,.86,r/radius+.5*(column-.5));
  alpha=alpha*feather(.45,.89,r/radius)+hot*.66;
  col+=tint*hot*(.62+column);
 }else if(form==SPLATTER && family!=5){
  float x=r/max(.05,rim);
  float drops=step(.65,n(p*3.1))*feather(.56,1.28,x);
  float spine=pow(sat(.5+.5*sin(a*23.+sin(a*7.))),10.);
  alpha=(.47+alpha*.53)*max(feather(.44,.54,x-f*.42-spine*.34),drops);
  col+=tint*.46*drops;
 }else if(form==EXPLODE || (form==ROCKET && !flying)){
  float blast=ridge(r-rim-f*.24,.05)*feather(.12,.38,life);
  col+=tint*blast;
  alpha+=blast*.74;
 }
 }\n float edge=min(min(UV.x,UV.y),min(1.-UV.x,1.-UV.y));
 COLOR=vec4(clamp(col,vec3(0.),vec3(1.)),sat(alpha)*opacity*smoothstep(.0,.035,edge));
}
"""
const ELEMENTS := ["Fire","Charm","Acid","Death","Holy","Blood","Frost","Slime","Smoke","Water","Magic"]
const NOISE := preload("res://hearth20/fx_noise.png")
const FORMS:={"beam":1,"breath":2,"sparkle":3,"missile":4,"bubbling":5,"nova":6,"bomb":7,"burst":8,"shield":9,"glow":10,"pooling":11,"splatter":12,"burn":13,"explode":14,"rocket":15}
static func front_at(kind: String, life: float) -> float:
	if kind=="breath":return lerpf(.0,1.16,smoothstep(.0,.18,life))
	if kind=="nova":return .065+.935*(1.-pow(1.-clampf(life,0.,1.),2.8))
	return 1.
static var program: Shader
var layers := {}
static func span(kind: String) -> float:
	if kind in ["rocket","bomb","explode","burst","nova","splatter"]: return 1.62
	if kind=="missile":return .72
	if kind in ["shield","glow","sparkle"]: return 1.02
	return 1.18

func update_event(event: Dictionary, a: Vector2, b: Vector2, pixels: float, age: float, travel: float) -> void:
	var id:=str(event.id)
	var style:=str(event.get("effect","rocket"))
	var family:=ELEMENTS.find(Hearth20BoardTools.fx_material(event))
	var shot:=travel>0. and age<travel
	var line:=style in ["beam","breath"]
	var radius:=span(style)
	var unit:=maxf(1.,pixels)
	var axis:=b-a
	var length:=axis.length()/unit
	var progress:=clampf(age/maxf(.001,travel),0.,1.)
	var life:=clampf((age-travel)/maxf(.01,event.impact_duration_usec*.000001),0.,1.)
	var margin:=radius*1.45
	var width:=(minf(2.8,length*progress)+.35 if shot else length if line else 0.)
	var extent:=Vector2(width+margin*2.,margin*2.)
	if not layers.has(id):
		if not program:
			program=Shader.new()
			program.code=CODE.replace("void fragment()",Elements.CODE+"\nvoid fragment()")
		var tile:=ColorRect.new()
		tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
		var mat:=ShaderMaterial.new()
		mat.shader=program
		mat.set_shader_parameter("turbulence",NOISE)
		mat.set_shader_parameter("family",family)
		mat.set_shader_parameter("form",FORMS.get(style,0))
		mat.set_shader_parameter("radius",radius)
		mat.set_shader_parameter("erupting",radius>1.5)
		mat.set_shader_parameter("dye",Color(event.get("color","#ff682b")))
		mat.set_shader_parameter("entropy",float(int(event.get("seed",42))%803)/803.)
		tile.material=mat
		add_child(tile)
		layers[id]=tile
	var part: ColorRect=layers[id]
	part.visible=true
	var endpoint:=Vector2(width+margin,margin)
	part.size=extent*unit
	part.rotation=axis.angle() if shot or line or style=="missile" else 0.
	part.position=(a.lerp(b,progress) if shot else b)-(endpoint*unit).rotated(part.rotation)
	var m:=part.material as ShaderMaterial
	m.set_shader_parameter("extent",extent)
	m.set_shader_parameter("endpoint",endpoint)
	m.set_shader_parameter("seconds",age if shot else maxf(0.,age-travel))
	m.set_shader_parameter("phase",life)
	m.set_shader_parameter("front",front_at(style,life))
	m.set_shader_parameter("reach",length)
	m.set_shader_parameter("progress",progress)
	m.set_shader_parameter("flying",shot)
	m.set_shader_parameter("opacity",smoothstep(0.,.075,age)*(1.-smoothstep(.68,1.,life))*.92)

func prune(ids: Dictionary) -> void:
	for key in layers.keys():
		if not ids.has(key):
			layers[key].queue_free()
			layers.erase(key)

