shader_type canvas_item;

// 2D 伪 3D 单点透视梯形变形着色器（用于对战台 45° 俯视视角）
uniform float tilt_amount : hint_range(0.0, 1.0) = 0.0;
uniform float depth_bias : hint_range(0.0, 0.35) = 0.14;
uniform float lane_offset : hint_range(-1.0, 1.0) = 0.0;

void fragment() {
	if (tilt_amount <= 0.001) {
		COLOR = texture(TEXTURE, UV) * COLOR;
	} else {
		float t = tilt_amount;
		// 纵深压缩：远处(y=0)更窄，近处(y=1)更宽
		float top_inset = depth_bias * t;
		// 单点透视：左列(lane_offset=-1)顶部向右倾斜汇聚，右列(+1)顶部向左汇聚
		float shear = lane_offset * 0.065 * t * (1.0 - UV.y);
		float row_scale = mix(1.0 - top_inset * 2.0, 1.0 + top_inset * 0.35, UV.y);
		float mapped_x = (UV.x - 0.5 - shear) / max(row_scale, 0.1) + 0.5;
		// 透视非线性 Y 校正（远处像素更紧凑）
		float mapped_y = pow(clamp(UV.y, 0.0, 1.0), mix(1.0, 1.16, t));

		if (mapped_x < 0.0 || mapped_x > 1.0 || mapped_y < 0.0 || mapped_y > 1.0) {
			// 在梯形底部外沿绘制极淡的地面接触阴影，增强立体贴地感
			float shadow_band = smoothstep(0.92, 1.0, UV.y) * smoothstep(0.08, 0.0, abs(mapped_x - clamp(mapped_x, 0.0, 1.0)));
			COLOR = vec4(0.0, 0.0, 0.0, shadow_band * 0.28 * t);
		} else {
			vec4 tex = texture(TEXTURE, vec2(mapped_x, mapped_y));
			// 顶部微暗、底部微亮，模拟俯视桌面的顶部打光层次
			float shade = mix(0.86, 1.04, UV.y);
			COLOR = vec4(tex.rgb * shade, tex.a) * COLOR;
		}
	}
}
