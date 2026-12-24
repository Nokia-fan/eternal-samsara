shader_type canvas_item;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float glow = max(0.0, 1.0 - length(centered * vec2(0.9, 1.45)));
	float edge = smoothstep(0.3, 0.82, length(centered * vec2(0.8, 1.25)));
	vec3 base = vec3(0.025, 0.043, 0.068);
	vec3 lit = vec3(0.12, 0.17, 0.22);
	vec3 color = mix(base, lit, glow * 0.46);
	color = mix(color, vec3(0.014, 0.024, 0.04), edge * 0.55);
	COLOR = vec4(color, 0.96);
}
