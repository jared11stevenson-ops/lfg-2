shader_type spatial;
// Office tower with interior-mapped rooms: every window is a parallax room, no geometry.
uniform vec3 wall : source_color = vec3(.09,.09,.1);
uniform vec2 cell = vec2(3.2,3.6);
uniform float lit = .35;
uniform float seed = 0.;
uniform vec3 warm : source_color = vec3(1.,.72,.42);
uniform vec3 cool : source_color = vec3(.55,.8,1.);
uniform float power = 1.6;
varying vec3 wp; varying vec3 wn;
float h(vec2 p){ return fract(sin(dot(p+seed,vec2(127.1,311.7)))*43758.5453); }
void vertex(){ wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; wn=normalize(mat3(MODEL_MATRIX)*NORMAL); }
void fragment(){
	vec3 V=normalize(wp-CAMERA_POSITION_WORLD); 
	ALBEDO=wall; ROUGHNESS=.8;
	if(abs(wn.y)<.5){
		vec3 t=abs(wn.x)>.5?vec3(0.,0.,sign(-wn.x)):vec3(sign(wn.z),0.,0.);
		vec2 p=vec2(dot(wp,t),wp.y)/cell; vec2 id=floor(p), f=fract(p);
		vec2 fw=fwidth(p); float aa=max(fw.x,fw.y);
		vec2 e=smoothstep(vec2(.07,.13),vec2(.07,.13)+max(fw,vec2(.004)),f)*smoothstep(vec2(.07,.10),vec2(.07,.10)+max(fw,vec2(.004)),1.-f);
		float win=e.x*e.y*step(1.,p.y);
		float mull=1.-smoothstep(.008,.012+aa,abs(f.x-.5)); 
		vec3 d=vec3(dot(V,t),V.y,-dot(V,wn)); d.xy/=cell; d.z=max(d.z,.02)/3.2;
		vec3 o=vec3(f,0.); vec3 inv=1./(d+vec3(1e-5)); vec3 k=max((vec3(0.)-o)*inv,(vec3(1.)-o)*inv);
		float tt=min(k.x,min(k.y,k.z)); vec3 q=o+d*tt;
		float r=h(id), r2=h(id+7.3), on=step(1.-lit,r);
		vec3 lc=mix(warm,cool,step(.62,r2));
		vec3 room=mix(vec3(.34),vec3(.5,.42,.36),r2);
		if(k.y<=k.x&&k.y<=k.z){ room=d.y>0.?mix(room,vec3(3.2),step(abs(q.x-.5),.22)*step(abs(fract(q.z*2.)-.5),.18)):room*.4; }
		else if(k.z<k.x){ float s=step(.5,h(id+floor(q.xy*vec2(5.,4.))*1.7)); room*=mix(1.,.45+.8*h(floor(q.xy*vec2(20.,4.))+id),step(q.y,.62)*s); }
		room*=mix(.35,1.,q.y)*mix(1.,.55,q.z);
		float blind=step(.72,h(id+3.1))*step(1.-h(id+5.)*.8,f.y); room=mix(room,vec3(.5)*(.8+.2*sin(f.y*160.)),blind);
		float fade=smoothstep(.9,.25,aa); 
		vec3 em=room*lc*on*power*mix(.5,1.,fade);
		vec3 wc=wall*(.8+.3*h(id*1.7))*(.75+.25*step(.05,f.y));
		ALBEDO=mix(wc,vec3(.012,.016,.022),win); ROUGHNESS=mix(.72,.06,win*(1.-mull)); METALLIC=mix(0.,.35,win);
		EMISSION=em*win*(1.-mull);
	}
}
