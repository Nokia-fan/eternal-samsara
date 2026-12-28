extends SceneTree
## 逐号手工判据，使用公开的独立小局驱动。每局重新建局，分开记录菜单和实值。
class Trial extends "res://tests/m23_review/trial.gd":
	# 初始乘员由场景直接布置，先建立组群修正，不额外触发进场。
	func begin(row: PackedStringArray) -> void:
		super(row)
		preload("res://core/VehicleGroups.gd").refresh(s)
		original = F.state(s)

func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	CardDatabase.initialize()
	var file := FileAccess.open("res://tests/g2_review/boundaries.psv",FileAccess.READ)
	assert(file and file.get_line().begins_with("试次|初态"))
	var records := {}
	var checks := 0
	var failed := 0
	while not file.eof_reached():
		var line := file.get_line()
		if line.is_empty() or line.begins_with("#"): continue
		var row := line.split("|")
		assert(row.size() == 6 and row[0] not in records,line)
		var result := Trial.new().run(row)
		records[row[0]] = result
		checks += result.checks.size()
		if not result.ok:
			failed += 1
			print("FAIL|",result.id,"|"," / ".join(result.issues).left(280))
	var out := OS.get_environment("G2_RESULTS")
	if not out.is_empty():
		var dst := FileAccess.open(out,FileAccess.WRITE)
		assert(dst)
		dst.store_line(JSON.stringify(records))
		dst.close()
	assert(checks > 0)
	print("G2_BOUNDARIES trials=",records.size()," checks=",checks," failures=",failed)
	quit(1 if failed else 0)
