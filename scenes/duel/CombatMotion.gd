extends Node2D
## 战斗已由规则层结算。本节点只接管可见卡图，不移动战位或接收输入。
const WINDUP := 0.115
const RETURN := 0.240
const LINGER := 0.62
const Style := preload("res://scenes/duel/DuelStyle.gd")

var attacker: Node2D
var defender: Node2D
var origin: Vector2
var goal: Vector2
var contact: float
var freeze: float
var timeline: Tween
var _life: Control
var _amount: int
var _reduced: bool
var _hit := Label.new()
var _safe: Rect2
var _age := -1.0
var _direction: Vector2
var _reach := 38.0
var _finished := false
var _source_face: TextureRect
var _target_face: TextureRect

func _point(control: Control) -> Vector2:
	return to_local(control.get_global_transform() * (control.size * 0.5))

func _card(slot: BoardSlot, in_front: bool) -> Node2D:
	var face := slot.art
	if not slot.occupying_unit or slot.occupying_unit.face_down or not face.visible or not face.texture:
		return null
	# 此时真实单位可能已被移出棋盘。只带走当前正面，绝不查询隐藏卡图。
	if slot.occupying_unit.card_data.card_type != Enums.CardType.BATTLE_SPIRIT:
		return null
	var body := Node2D.new()
	body.name = "Charger" if in_front else "Receiver"
	body.z_index = -1 if in_front else -2
	add_child(body)
	body.position = _point(face)
	var sprite := Sprite2D.new()
	body.add_child(sprite)
	sprite.texture = face.texture
	sprite.material = BoardSlot.CARD_FILTER
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.global_transform = face.get_global_transform() * Transform2D(0.0,face.size * 0.5)
	sprite.scale *= face.size / face.texture.get_size()
	if in_front:
		_reach = minf(sprite.scale.x * sprite.texture.get_width(),sprite.scale.y * sprite.texture.get_height()) * 0.39
	face.self_modulate.a = 0.0
	if in_front: _source_face = face
	else: _target_face = face
	return body

func _release_cards() -> void:
	if _finished: return
	_finished = true
	for face: TextureRect in [_source_face,_target_face]:
		if is_instance_valid(face): face.self_modulate.a = 1.0
	if attacker: attacker.hide()
	if defender: defender.hide()

func _exit_tree() -> void:
	_release_cards()

func play(source: Control, target: Control, amount: int, safe: Rect2, actor: UnitInstance = null) -> void:
	name = "CombatFeedback"
	z_index = 24
	_amount = amount
	_safe = safe.grow(-14)
	_reduced = bool(GameSettings.get_val("reduce_motion",false))
	origin = _point(source)
	goal = _point(target)
	if not target is BoardSlot:
		_life = target
	if not _reduced:
		if source is BoardSlot and (not actor or source.occupying_unit == actor):
			attacker = _card(source,true)
		if attacker: origin = attacker.position
		if target is BoardSlot:
			defender = _card(target,false)
			if defender: goal = defender.position
	# 远距离直击多留一点飞行时间，近身交战保持干脆。
	contact = 0.0 if _reduced else WINDUP + clampf(0.116 + origin.distance_to(goal) * 0.000075,0.125,0.196)
	freeze = 0.0 if _reduced else (0.082 if amount >= 6 or _life != null else 0.055)
	_hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit.z_index = 1
	_hit.text = "−%d" % amount if amount else "0"
	_hit.add_theme_color_override("font_color",Color("ffdb8f") if amount else Style.LIGHT)
	_hit.add_theme_color_override("font_outline_color",Color("471113"))
	_hit.add_theme_constant_override("outline_size",10)
	_hit.add_theme_font_size_override("font_size",56)
	add_child(_hit)
	_hit.pivot_offset = _hit.get_minimum_size() * 0.5
	_sample(0.0)
	var duration := contact + LINGER
	timeline = create_tween()
	timeline.tween_method(_sample,0.0,duration,duration * GameSettings.get_anim_scale())
	timeline.tween_callback(queue_free)

func _sample(t: float) -> void:
	# 取消直击提示会重新排版生命数字，跟随它最终的屏幕坐标。
	if is_instance_valid(_life) and _age < 0.0:
		goal = _point(_life)
	_age = t - contact
	_direction = origin.direction_to(goal)
	if not _reduced and not _finished:
		if attacker: _charge(t)
		if defender and _age >= 0.0: _recoil()
		if _age >= freeze + RETURN: _release_cards()
	_hit.visible = _age >= 0.0
	if _hit.visible:
		var peak := clampf(_age / 0.065,0.0,1.0)
		var lift := 1.0 - pow(1.0 - clampf(_age / 0.44,0.0,1.0),2)
		var pulse := lerpf(0.70,1.32,peak) - 0.32 * smoothstep(0.065,0.18,_age)
		_hit.scale = Vector2.ONE if _reduced else Vector2.ONE * pulse
		var pos := goal - _hit.pivot_offset
		if not _reduced:
			pos.y += (52 if pos.y < _safe.position.y + 55 else -52) * lift
		_hit.position = pos.clamp(_safe.position,_safe.end - _hit.pivot_offset * 2)
		_hit.modulate.a = 1.0 - smoothstep(0.39,LINGER,_age)
	queue_redraw()

func _charge(t: float) -> void:
	var distance := origin.distance_to(goal)
	var pull := origin - _direction * clampf(distance * 0.078,12.0,32.0)
	var end := goal - _direction * minf(_reach,distance * 0.24)
	var angle := -1.0 if _direction.y < 0.0 else 1.0
	var zoom := 1.035
	var lean := 3.0 * angle
	if t < WINDUP:
		var u := sin(t / WINDUP * PI * 0.5)
		attacker.position = origin.lerp(pull,u)
		zoom = lerpf(1.0,1.10,u)
		lean = -4.0 * angle * u
	elif t < contact:
		var v := (t - WINDUP) / (contact - WINDUP)
		var f := v * v
		attacker.position = pull.lerp(end,f) + _direction.orthogonal() * sin(f * PI) * minf(21,distance * 0.04)
		zoom = lerpf(1.10,zoom,f)
		lean = lerpf(-4.0 * angle,lean,f)
	elif _age <= freeze:
		attacker.position = end
	else:
		var u := clampf((_age - freeze) / RETURN,0.0,1.0)
		var overshoot := origin - _direction * minf(8,distance * 0.024)
		if u < 0.78:
			attacker.position = end.lerp(overshoot,1.0 - pow(1.0 - u / 0.78,3))
		else:
			attacker.position = overshoot.lerp(origin,smoothstep(0.78,1.0,u))
		zoom = lerpf(zoom,1.0,u)
		lean *= 1.0 - u
	attacker.scale = Vector2.ONE * zoom
	attacker.rotation = deg_to_rad(lean)
	if not is_instance_valid(_source_face) or _source_face.self_modulate.a > 0.0:
		attacker.modulate.a = 1.0 - smoothstep(freeze,freeze + 0.14,_age)

func _recoil() -> void:
	var wave := sin(clampf(_age / 0.24,0.0,1.0) * PI) * exp(-_age * 6.0)
	var kick := wave * (1.0 if _amount > 0 else 0.24)
	defender.position = goal + _direction * 27.0 * kick
	defender.rotation = deg_to_rad(7.0 * kick * signf(_direction.y))
	defender.modulate = Color.WHITE * (1.0 + 1.35 * (1.0 - smoothstep(0.0,0.14,_age)) if _amount > 0 else 1.0)
	defender.modulate.a = 1.0
	# 已离场的目标仍显示到接触帧，再淡出。空位重新放置的单位不参与此次动画。
	if not is_instance_valid(_target_face) or _target_face.self_modulate.a > 0.0:
		defender.modulate.a = 1.0 - smoothstep(0.07,0.24,_age)

func _draw() -> void:
	if _reduced: return
	# 载具或卡图尚未载入时仍要标出出击者，不补造卡图。
	if not attacker and _age < 0.0:
		var f := pow(clampf(1.0 + _age / contact,0.0,1.0),2)
		draw_line(origin.lerp(goal,maxf(0.0,f - 0.24)),origin.lerp(goal,f),Style.CYAN,6.0,true)
		return
	if _age < 0.0 or _age >= 0.30 or _amount <= 0: return
	var u := _age / 0.30
	var fade := 1.0 - u
	var radius := (110.0 if _life != null or _amount >= 6 else 81.0)
	var gold := Color(1.0,0.78,0.37,fade * fade)
	draw_arc(goal,radius * (1.0 - pow(fade,3)),0,TAU,48,gold,4.0 * fade,true)
	for i in 12:
		var axis := _direction.rotated(TAU * i / 12.0 + 0.32)
		var length := radius * (0.60 + 0.22 * (i % 3))
		draw_line(goal + axis * length * (1.0 - fade * fade),goal + axis * length * (1.0 - fade * fade * fade + 0.24 * fade),gold,3.0 * fade,true)
	var flash := 1.0 - smoothstep(0.025,0.15,_age)
	# 闪光消失前宽度接近零，浮点取整会把两个顶点合成一个，无法三角化。
	if flash < 1.0 / 255.0 or _direction.is_zero_approx(): return
	for tilt: float in [-0.63,0.87]:
		var axis := _direction.rotated(tilt)
		var tip := axis * radius * (1.28 - u)
		var side := axis.orthogonal() * 7.0 * flash
		draw_colored_polygon(PackedVector2Array([goal - tip,goal + side,goal + tip,goal - side]),Color(1.0,0.95,0.76,flash))
