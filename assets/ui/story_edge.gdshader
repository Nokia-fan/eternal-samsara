shader_type canvas_item;

// Feather the outer edges of inset group compositions. Keep faces and props clear.
void fragment() {
	float top = smoothstep(0.0, 0.115, UV.y);
	float bottom = smoothstep(0.0, 0.19, 1.0 - UV.y);
	COLOR.a *= top * bottom * smoothstep(0.0, 0.15, UV.x);
}
