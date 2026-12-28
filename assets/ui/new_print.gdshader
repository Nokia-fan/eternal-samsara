shader_type canvas_item;
render_mode unshaded;
uniform float progress : hint_range(0.0, 1.0) = 0.0;

// UVs cover just the face, including when the control is letterboxed.
void fragment() {
	float offset = dot(UV, vec2(0.68, 0.32)) - mix(-0.24, 1.24, progress);
	float broad = 1.0 - smoothstep(0.0, 0.23, abs(offset));
	float line = 1.0 - smoothstep(0.0, 0.042, abs(offset + 0.03));
	float split = 1.0 - smoothstep(0.0, 0.008, abs(offset - 0.06));
	vec3 tint = mix(vec3(0.53, 0.87, 1.0), vec3(1.0, 0.84, 0.47), smoothstep(-0.15, 0.15, offset));
	COLOR.rgb += (vec3(1.0) - COLOR.rgb) * tint * (0.18 * broad + 0.32 * line + 0.13 * split);
}
