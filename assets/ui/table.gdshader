shader_type canvas_item;
render_mode unshaded;
uniform bool catalog = false;
uniform vec3 base_dark = vec3(0.032, 0.063, 0.100);
uniform vec3 base_light = vec3(0.110, 0.230, 0.280);
uniform vec3 top_tint = vec3(0.320, 0.085, 0.025);
uniform vec3 bottom_tint = vec3(0.040, 0.120, 0.150);
uniform vec3 ring_tint = vec3(0.340, 0.210, 0.065);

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
	vec3 col = mix(base_dark, base_light, dust);
	col += top_tint * smoothstep(.2, 1., -v.y) * dust;
	col += bottom_tint * smoothstep(.1, 1., v.y) * dust;
	col += ring_tint * exp(-abs(r - .9) * 6.) * dust;
	col *= 1. - .64 * smoothstep(.98, 1.95, r);
	col += (hash(floor(p)) - .5) * .033;
	if (catalog) col *= .53;
	COLOR = vec4(col, 1.);
}
