shader_type sky;
uniform float drift = 0.0;
uniform int palette = 0;
uniform vec3 sun_dir = vec3(0.215,0.247,-0.944);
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
float fbm(vec2 uv){
	float s=0.,w=.54;
	for(int i=0;i<5;i++){
		s+=noise(uv)*w;
		uv=mat2(vec2(1.68,1.24),vec2(-1.24,1.68))*uv;
		w*=.50;
	}
	return s;
}
void sky(){
	vec3 d=EYEDIR;
	vec3 sun=normalize(sun_dir);
	float h=max(0.,d.y);
	float r=distance(d,sun);
	float halo=exp(-3.25*r);
	vec3 high=vec3(.018,.105,.22);
	vec3 base=mix(vec3(.20,.44,.56),vec3(1.42,.49,.20),exp(-1.4*r));
	vec3 c=mix(base,high,smoothstep(.02,.73,h));
	c+=vec3(1.55,.47,.075)*halo;
	vec2 uv=d.xz/max(.04,h+.028)*vec2(.56,1.26)+vec2(drift,4.32);
	float n=fbm(uv+fbm(uv*.42)*.9);
	float plane=smoothstep(.04,.14,h)*(1.-smoothstep(.48,.96,h));
	float cloudy=smoothstep(.415,.63,n)*plane;
	vec3 cloud=mix(vec3(.11,.175,.28),vec3(.73,.295,.17),halo*1.44);
	cloud+=vec3(1.3,.50,.16)*(1.-smoothstep(.42,.64,n))*(.10+halo*1.7);
	c=mix(c,cloud,cloudy*.84);
	c+=vec3(3.8,1.32,.32)*exp(-r*13.);
	c+=vec3(7.5,4.95,1.8)*(1.-smoothstep(.047,.049,r))*(1.-.6*cloudy);
	c+=vec3(.6,.16,.05)*exp(-abs(sun.y-d.y)*88.)*exp(-r*2.3);
	if(palette==1){
		c=c*vec3(.7,.58,.92)+vec3(.085,.02,.18)*(1.-min(1.,h*2.));
	}
	if(palette==2){
		c=mix(c.bgr,c,0.24)*vec3(.64,.98,1.13);
	}
	COLOR=c;
}
