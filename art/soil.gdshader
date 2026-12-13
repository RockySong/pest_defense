shader_type spatial;
varying vec3 world;
uniform float relief = 0.0;
float hash(vec2 p){
	vec3 a=fract(vec3(p.xyx)*vec3(.1031,.11369,.13787));
	a+=dot(a,a.yzx+19.19);
	return fract((a.x+a.y)*a.z);
}
float noise(vec2 p){
	vec2 i=floor(p),f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	vec2 p=world.xz;
	float n=noise(p*.23+relief)*.53+noise(p*.84)*.29+noise(p*3.9)*.18;
	float stone=noise(p*6.4);
	float fine=hash(floor(p*43.));
	float track=min(min(abs(p.x-1.35),abs(p.x+1.35)),min(abs(abs(p.x)-abs(p.y)*.68),abs(abs(p.x)-abs(p.y)*1.42)));
	float wet=smoothstep(.50,.74,n+stone*.05);
	vec3 soil=mix(vec3(.044,.066,.072),vec3(.16,.215,.20),n);
	vec3 moss=mix(vec3(.023,.081,.07),vec3(.136,.226,.104),n);
	vec3 c=mix(soil,moss,smoothstep(.62,1.75,track+n*1.65-.7));
	c=mix(c,vec3(.27,.21,.155),.57*(1.-smoothstep(.28,1.96,track+n*.95)));
	c*=.59+.53*stone+.19*fine;
	c=mix(c,vec3(.052,.11,.14),wet*.79);
	ALBEDO=c;
	ROUGHNESS=mix(.91,.18,wet);
	SPECULAR=.44;
	NORMAL=normalize(NORMAL+vec3(dFdx(stone),dFdy(stone),0.)*.25);
}
