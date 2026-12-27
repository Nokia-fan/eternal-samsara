extends Container
## 两端的计数使用同一行。手机横屏时额外卡组与魔法区并排，不压缩触摸热区。
var target := 72.0
var _header := 80.0

func configure(touch_size: float, header: float) -> void:
	_header = header
	target = touch_size
	queue_sort()

func _notification(what: int) -> void:
	if what != NOTIFICATION_SORT_CHILDREN or size.x < 1 or size.y < 1: return
	var half := floorf((size.y-66)*0.5)
	var compact := target > 94
	var row_h := maxf(target,roundf(half*0.4)) if compact else maxf(target,_header)
	var spell_h := roundf((half-row_h-14)*0.5)
	for p in 2:
		var count := get_node("P%dGravePanel" % p) as Panel
		var extra := get_node_or_null("P%dExtra" % p) as Button
		var magic := get_node("P%dMagicPanel" % p) as Panel
		if not extra: return
		fit_child_in_rect(count,Rect2(0,0 if p==1 else size.y-row_h,size.x,row_h))
		if compact:
			var row_y := row_h+8 if p==1 else size.y-half
			var w := maxf((size.x-6)*0.5,size.x-6-target)
			fit_child_in_rect(extra,Rect2(w+6,row_y,size.x-6-w,half-row_h-8))
			fit_child_in_rect(magic,Rect2(0,row_y,w,half-row_h-8))
		else:
			var extra_h := half-row_h-spell_h-14
			fit_child_in_rect(extra,Rect2(0,row_h+7 if p==1 else size.y-row_h-7-extra_h,size.x,extra_h))
			fit_child_in_rect(magic,Rect2(0,half-spell_h if p==1 else size.y-half,size.x,spell_h))
