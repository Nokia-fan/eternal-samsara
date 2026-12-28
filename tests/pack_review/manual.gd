extends "res://tests/g1_review/manual.gd"

## 离线看局。与自动复放共用初态，选择和让过留给操作人。
const PackArena := preload("res://tests/pack_review/arena.gd")

var check_all := OS.get_environment("PACK_CHECK_LAYOUTS") == "1"

func start() -> void:
	if not check_all:
		await super.start()
		return
	CardDatabase.initialize()
	rows = trial_rows()
	var checked := {}
	for i in rows.size():
		await switch_case(1)
		checked[rows[current][0]] = sample().before
	F.dump("layouts",checked)
	quit()

func trial_rows() -> Array[PackedStringArray]:
	return F.rows("manual_cases")

func is_original(row: PackedStringArray) -> bool:
	return row[0].begins_with("G1-") and ".extra-" not in row[0]

func trial_seed(row: PackedStringArray) -> int:
	if is_original(row): return 122700+int(row[0].substr(3,2))
	return 122700+row[0].replace(".extra-",".").hash()

func setup(row: PackedStringArray) -> GameState:
	var code := row[0].get_slice(".",0)
	if is_original(row): return F.scene(code.trim_prefix("G1-"),row[1])
	return PackArena.place_scenario(code,row[1])

func sample() -> Dictionary:
	var row := rows[current]
	if is_original(row): return super.sample()
	return {"trial":row[0],"before":PackArena._capture(arena.game_state)}

func show_trial(row: PackedStringArray) -> void:
	root.title = row[0]+"  "+row[4]+"  ·  F5 重置  PgUp / PgDn 切换"
	if not check_all and not is_original(row) and row[2].get_slice(" ",0) == "draw":
		arena._show_turn_start()
