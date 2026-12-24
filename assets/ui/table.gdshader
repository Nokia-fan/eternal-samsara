shader_type canvas_item;
render_mode unshaded;
uniform bool catalog = false;
float hash(vec2 p){
	vec3 q = fract(p.xyx * vec3(0.1031,0.1030,0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float cloud(vec2 p){
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec2 i=floor(p);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+1.0),f.x),f.y);
}
void fragment(){
	vec2 p = UV*vec2(1920.,1080.);
	vec2 v = (p-vec2(735.,409.))/410.;
	float r=length(v);
	float dust=cloud(p/210.)*.5+cloud(p/70.)*.27+cloud(p/18.)*.15+cloud(p/4.)*.08;
	vec3 col = mix(vec3(.032,.063,.10),vec3(.11,.23,.28),dust);
	col += vec3(.32,.085,.025)*smoothstep(.2,1.,-v.y)*dust;
	col += vec3(.04,.12,.15)*smoothstep(.1,1.,v.y)*dust;
	col += vec3(.34,.21,.065)*exp(-abs(r-.9)*6.)*dust;
	col *= 1.-.64*smoothstep(.98,1.95,r);
	col += (hash(floor(p))-.5)*.033;
	if (catalog) col *= .53;
	COLOR=vec4(col,1.);
}
