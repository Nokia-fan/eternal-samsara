shader_type canvas_item;

// 扫描卡缩成斜放的小手牌时，细小笔画会随移动闪烁。按屏幕像素取四个交错采样点。
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float footprint = max(length(dx / TEXTURE_PIXEL_SIZE), length(dy / TEXTURE_PIXEL_SIZE));
	float scale = smoothstep(1.0, 2.0, footprint);
	vec2 a = (0.375 * dx + 0.125 * dy) * scale;
	vec2 b = (0.125 * dx - 0.375 * dy) * scale;
	COLOR = tint * 0.25 * (
		texture(TEXTURE, UV - a) + texture(TEXTURE, UV + a) +
		texture(TEXTURE, UV - b) + texture(TEXTURE, UV + b));
}
