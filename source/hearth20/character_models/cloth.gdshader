shader_type spatial;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 dye : source_color = vec3(.45,.25,.7);
uniform int cloth_kind = 0;

void fragment() {
	vec3 tex = texture(albedo_map, UV).rgb;
	float high = max(tex.r,max(tex.g,tex.b));
	float low = min(tex.r,min(tex.g,tex.b));
	float delta = high-low;
	float saturation = delta/max(high,.001);
	float hue = 0.;
	if (delta>.001) {
		if (high==tex.r) hue=mod((tex.g-tex.b)/delta,6.)/6.;
		else if (high==tex.g) hue=((tex.b-tex.r)/delta+2.)/6.;
		else hue=((tex.r-tex.g)/delta+4.)/6.;
	}
	float mask = 0.;
	if (cloth_kind==0) mask=step(.35,saturation)*max(step(.89,hue),1.-step(.035,hue));
	if (cloth_kind==1) mask=(1.-smoothstep(.14,.27,saturation))*(1.-smoothstep(.22,.38,high));
	if (cloth_kind==2) mask=step(.035,hue)*(1.-step(.105,hue))*smoothstep(.18,.35,saturation)*(1.-smoothstep(.30,.55,high));
	if (cloth_kind==3) mask=smoothstep(.14,.20,hue)*(1.-smoothstep(.36,.43,hue))*smoothstep(.17,.32,saturation);
	if (cloth_kind==4) mask=(1.-smoothstep(.22,.42,saturation))*smoothstep(.32,.65,high);
	if (cloth_kind==5) mask=smoothstep(.68,.75,hue)*(1.-smoothstep(.97,1.,hue))*smoothstep(.26,.45,saturation);
	mask*=smoothstep(.012,.045,high);
	float shading=clamp(high*1.65,.12,1.12);
	ALBEDO=mix(tex,dye*shading,mask*.94);
	ROUGHNESS=.84;
}
