shader_type canvas_item;
render_mode unshaded;
uniform float phase;
void fragment(){
	vec2 p = UV*vec2(1024.,1536.);
	vec2 d = p-vec2(570.,820.);
	float t = phase*TAU;
	vec4 paint = texture(TEXTURE,UV);
	if (d.y > 0.) {
		// Only the reflected scene receives the normal field of the water.
		float surface = smoothstep(5.,46.,d.y);
		surface *= smoothstep(0.,26.,length((p-vec2(981.,1470.))*vec2(.79,1.0))-349.);
		surface *= smoothstep(0.,27.,length((p-vec2(42.,1480.))*vec2(.52,1.0))-142.);
		vec2 plane = d*vec2(1.,4.1);
		float r = length(plane);
		float wave = r*.037-3.*t;
		float a = cos(wave)*exp(-r*.0018);
		float b = sin(p.y*.098+sin(p.x*.015+t)+2.*t);
		float c = sin(p.y*.033+0.6*cos(p.x*.009-t)-t);
		float slope = a+.21*b+.25*c;
		vec2 offset = vec2(8.*slope, 2.5*a+1.2*c)*surface;
		paint = texture(TEXTURE,clamp(UV+offset/vec2(1024.,1536.),vec2(0.),vec2(1.)));
		paint.rgb += vec3(1.,.98,.76)*surface*(.11*pow(max(.0,slope),5.)+.016*c);
	}
	float radius = length(d*vec2(1.,8.));
	float band = fract(radius/220.-phase*2.);
	float light = pow(max(0.,cos(band*TAU)),28.)*(1.-smoothstep(30.,520.,radius));
	light *= smoothstep(0.,8.,d.y+12.)*(.58+.42*cos(p.x*.044+t));
	paint.rgb = mix(paint.rgb,vec3(1.,1.,.88),light*.84);
	COLOR=paint;
}
