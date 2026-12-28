extends SceneTree

## 仅供本地复测。打开和自动检查完全相同的起始局面，保留原有战场和操作。
const F := preload("res://tests/g1_review/fixture.gd")
const SCENE := preload("res://scenes/DuelArena.tscn")

class ReviewKeys extends Node:
	signal change(request: int)

	func _unhandled_key_input(event: InputEvent) -> void:
		if not event is InputEventKey or not event.pressed or event.echo: return
		match event.keycode:
			KEY_F5: change.emit(0)
			KEY_PAGEUP: change.emit(-1)
			KEY_PAGEDOWN: change.emit(1)
			_: return
		get_viewport().set_input_as_handled()

var rows: Array[PackedStringArray] = []
var current := -1
var arena: DuelArena
var switching := false
var keys: ReviewKeys

func _init() -> void:
	start.call_deferred()

func start() -> void:
	CardDatabase.initialize()
	rows = trial_rows()
	var wanted := OS.get_environment("G1_MANUAL")
	for index in rows.size():
		if rows[index][0] == wanted:
			current = index
			break
	if current == -1:
		push_error("找不到试次 "+wanted)
		quit(2)
		return
	keys = ReviewKeys.new()
	root.add_child(keys)
	keys.change.connect(switch_case)
	await switch_case(0)
	if OS.get_environment("G1_CHECK_KEYS") == "1":
		var samples := []
		samples.append(sample())
		for key: Key in [KEY_F5,KEY_PAGEDOWN,KEY_PAGEUP]:
			var down := InputEventKey.new()
			down.pressed = true
			down.keycode = key
			root.push_input(down,true)
			var up := InputEventKey.new()
			up.pressed = false
			up.keycode = key
			root.push_input(up,true)
			await process_frame
			while switching: await process_frame
			samples.append(sample())
		F.dump("manual",samples)
		quit()

func trial_rows() -> Array[PackedStringArray]:
	return F.rows("scenarios")

func sample() -> Dictionary:
	return {"trial":rows[current][0],"before":F.state(arena.game_state)}

func trial_seed(row: PackedStringArray) -> int:
	return 122700+int(row[0].left(2))

func setup(row: PackedStringArray) -> GameState:
	return F.scene(row[0].get_slice(".",0),row[1])

func show_trial(row: PackedStringArray) -> void:
	root.title = "G1-"+row[0]+"  "+row[4]+"  ·  F5 重置  PgUp / PgDn 切换"

func switch_case(delta: int) -> void:
	if switching: return
	switching = true
	current = posmod(current + delta,rows.size())
	var row := rows[current]
	if is_instance_valid(arena):
		arena.queue_free()
		await process_frame
		await process_frame
	seed(trial_seed(row))
	GameSettings.set_val("auto_pass_empty",false,false)
	GameSettings.set_val("mana_rule_mode","free_mana",false)
	arena = SCENE.instantiate()
	root.add_child(arena)
	await process_frame
	await process_frame
	TurnSteps.keep_opening(arena)
	await process_frame
	await process_frame
	arena.game_state = setup(row)
	arena.ai_opponent_toggle.button_pressed = false
	arena.log_text.clear()
	arena._refresh_ui()
	# 战场延迟处理布阵产生的触发。待无合法对象的事件出队后再记录可操作的初态。
	if not arena.game_state.pending_leave_triggers.is_empty():
		await process_frame
	show_trial(row)
	print(root.title)
	switching = false
