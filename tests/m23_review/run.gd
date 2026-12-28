extends SceneTree
const Trial := preload("res://tests/m23_review/trial.gd")

func _init() -> void:
	start.call_deferred()

func start() -> void:
	CardDatabase.initialize()
	var args := OS.get_cmdline_user_args()
	var group := args[0] if not args.is_empty() else "entry"
	var result := []
	var fail := 0
	var n := 0
	var done := {}
	for file: String in group.split(",",false):
		for row: PackedStringArray in Trial.rows(file):
			var code := row[0].get_slice(".",0)
			if args.size() > 2 and not row[0].begins_with(args[2]): continue
			assert(not done.has(row[0]),"试次重复 "+row[0])
			done[row[0]] = true
			var item := {"id":row[0],"issues":["修复前缺卡"],"ok":false,"checks":[]}
			if CardDatabase.get_card(code): item = Trial.new().run(row)
			n += item.checks.size()
			if not item.ok:
				print("FAIL|",item.id,"|"," / ".join(item.issues).left(340))
				fail += 1
			result.append(item)
	if args.size() > 1 and not args[1].is_empty():
		var output := FileAccess.open(args[1],FileAccess.WRITE)
		assert(output != null,args[1])
		output.store_line(JSON.stringify(result))
		output.close()
	print("M23_TRIALS groups=",group," trials=",result.size()," checks=",n," failed=",fail)
	quit(0 if fail == 0 else 1)
