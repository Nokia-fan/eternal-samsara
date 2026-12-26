shader_type canvas_item;

// 在纹理控件的局部空间变换顶点，保留 Godot 为裁片和等比覆盖算出的 UV。
// 直接把整张卡的 UV 当作局部坐标会采到战位之外的费用角标。
uniform float tilt_amount : hint_range(0.0, 1.0) = 0.0;
uniform float depth_bias : hint_range(0.0, 0.35) = 0.1;
uniform float lane_offset : hint_range(-1.0, 1.0) = 0.0;
uniform vec2 rect_size = vec2(1.0);

void vertex() {
	vec2 pos = VERTEX / max(rect_size, vec2(1.0));
	float far_edge = (1.0 - pos.y) * tilt_amount;
	float offset = (1.0 - 2.0 * pos.x) * depth_bias - lane_offset * 0.04;
	VERTEX.x += rect_size.x * far_edge * offset;
}
