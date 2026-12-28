shader_type canvas_item;

// 保留控件色和淡入透明度。缩小实卡时从像素覆盖的原图区域取四点均值。
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 span = fwidth(UV);
	vec2 scale = span / TEXTURE_PIXEL_SIZE;
	// 横竖卡面共用材质。近方形的字体图集和按钮底框，以及大图，保留引擎采样。
	float aspect = TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y;
	if ((aspect > 1.15 || aspect < 0.87) && min(scale.x, scale.y) > 2.05) {
		vec2 a = span * vec2(0.375, 0.125);
		vec2 b = span * vec2(0.125, -0.375);
		COLOR = tint * 0.25 * (
			texture(TEXTURE, UV + a) + texture(TEXTURE, UV - a) +
			texture(TEXTURE, UV + b) + texture(TEXTURE, UV - b)
		);
	}
}
