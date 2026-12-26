extends RefCounted
## Brief, interruptible UI transitions. No per-frame polling or pending timers.
const Settings := preload("res://core/GameSettings.gd")
const REVEAL_META := &"wheel_enter_motion"

static func tween(target: Node) -> Tween:
	return target.create_tween().set_speed_scale(1.0 / Settings.get_anim_scale())

static func reveal(target: Control, start: float = 0.5) -> void:
	var previous: Tween = target.get_meta(REVEAL_META) if target.has_meta(REVEAL_META) else null
	if previous and previous.is_valid():
		previous.kill()
	target.modulate.a = 1.0
	if not target.is_visible_in_tree() or Settings.get_val("reduce_motion", false):
		return
	var motion := tween(target)
	target.set_meta(REVEAL_META, motion)
	motion.tween_property(target, "modulate:a", 1.0, 0.16).from(start).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
