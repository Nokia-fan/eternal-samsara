extends SceneTree
## 按独立试次换入 G2 同类印次，支援牌与对手保留原印。分版断言在下方列明。
const Trial := preload("res://tests/m23_review/trial.gd")
const TABLE := "res://tests/pack_review/paired.psv"

func _init() -> void:
	_run.call_deferred()

func _groups() -> PackedStringArray:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): return args[0].split(",",false)
	var found := PackedStringArray()
	for file: String in DirAccess.get_files_at(Trial.BASE):
		if not file.ends_with(".psv"): continue
		var table := FileAccess.open(Trial.BASE+file,FileAccess.READ)
		if table and table.get_line().begins_with("试次|初态|行动|"):
			found.append(file.get_basename())
	found.sort()
	return found

## 版本差异只替换该试次的条件或预期。保留原组核对各自版本。
func _edition(row: PackedStringArray) -> void:
	match row[0]:
		"G2-124.group":
			# 换为 G2 印号后，字符串排序位置在 G1 与 M2 之间。
			row[4] = row[4].replace("M2-24,M3-40,G2-124","G2-124,M2-24,M3-40")
		"G2-153.steal","G2-153.pierce":
			row[3] = ""
			row[4] = row[4].replace("count=1","count=0")
			row[5] = "本号自动按玩家实伤治疗，不等待选择。M2-67 旧界面版按调整作触发。"
		"G2-153.blocked","G2-153.both":
			row[4] = row[4].replace("l=21","l=25")
			row[5] = "对方禁止触发，不能舍弃卡组顶，但本号仍按实伤自动治疗四。"
		"G2-153.after":
			row[3] = ""
			row[4] = row[4].replace("count=1","count=0")
			row[5] = "对方禁触发来源失效，本号仍为自动治疗。"
		"G2-218.attack","G2-218.defend":
			row[4] = row[4].replace("absent.1=","has.1=")
			row[5] = "G2 战斗中包含攻守双方，M2 只含攻击者。"
		"G2-141.rebel":
			row[1] = "h=M2-99 a=*,M2-57"
			row[4] = "ok=1 a1.power=5/5 a2.power=6/6"
			row[5] = "本号为蛮牙，M2 为反抗军。增幅只给后者。"
		"G2-213.lethal":
			row[4] = row[4].replace("g.sort=M2-52,*","g.sort=*,M2-52")
			row[5] += " 令排序后的 G2 印号居首。"
		"G2-119.counter":
			row[3] = row[3].replace("移回卡组底","移出游戏")
			row[4] = row[4].replace("t.last=G1-07","r=G1-07")
			row[5] = "此印将使用中战魂移出游戏。"
		"G2-160.under":
			row[3] = "祭魂召唤"
			row[4] = "count=1 h=M2-104 r=*"
			row[5] = "暗一可回收移出区混乱魔法，区别于 M2 的暗二。"

func _run() -> void:
	CardDatabase.initialize()
	var source := FileAccess.open(TABLE,FileAccess.READ)
	assert(source)
	var map := {}
	source.get_line()
	while not source.eof_reached():
		var row := source.get_line().split("|")
		if row.size() < 2 or row[1].begins_with("M1-"): continue
		if not row[0].begins_with("G2-"): continue
		assert(row[1] not in map,row[1])
		map[row[1]] = row[0]
	var covered := {}
	var summary := []
	var count := 0
	var failed := 0
	var groups := _groups()
	var selected := OS.get_environment("G2_ONLY").split(",",false)
	assert(not groups.is_empty() and not map.is_empty())
	for file: String in groups:
		for original: PackedStringArray in Trial.rows(file):
			var key := original[0].get_slice(".",0)
			if key not in map: continue
			var id: String = map[key]
			if not selected.is_empty() and not selected.has(id): continue
			var row := original.duplicate()
			for i in 5: row[i] = row[i].replace(key,id)
			_edition(row)
			var sample := Trial.new().run(row)
			var issue := " / ".join(sample.issues)
			if not sample.ok:
				print("FAIL|",file,"|",row[0],"|",issue.left(400))
				failed += 1
			covered[id] = true
			count += sample.checks.size()
			summary.append([file,original[0],row[0],row[1],row[2],row[3],row[4],row[5],sample.issues,sample.checks])
	var path := OS.get_environment("G2_RESULTS")
	if not path.is_empty():
		var output := FileAccess.open(path,FileAccess.WRITE)
		assert(output)
		output.store_line(JSON.stringify(summary))
		output.close()
	assert(not summary.is_empty() and count > 0,"没有可复测的异印试次")
	print("G2_REPRINT_M23 groups=",groups.size()," mapped=",map.size()," represented=",covered.size()," trials=",summary.size()," assertions=",count," fail=",failed)
	quit(1 if failed else 0)
