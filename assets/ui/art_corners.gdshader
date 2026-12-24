shader_type canvas_item;

void fragment() {
	vec2 uv = UV;
	float corner_cut = 0.22 * (1.0 - smoothstep(0.0, 0.24, uv.y));
	if (uv.x < corner_cut || uv.x > 1.0 - corner_cut) {
		discard;
	}
	COLOR = texture(TEXTURE, UV) * COLOR;
}
