extends SceneTree
## Compare the read-only album against the reviewed text. No profile is loaded.
const Prints := preload("res://scenes/PrintShowcase.gd")
const Credits := preload("res://scenes/ArtCredits.gd")
const Revisions := "res://data/cards/recovered_images.json"
const Audit := "res://docs/cards/illustration_audit.json"
const Reviews := "res://docs/design/art_checks.json"
const RepairCounts := {
	"res://docs/cards/repair27.json": 27,
	"res://docs/cards/repair6.json": 6,
	"res://docs/cards/repair2.json": 2,
}

func _repair_hash(row: Dictionary,folder: String) -> String:
	var entry: Variant = row.get(folder,"")
	return str(entry.get("sha256","")) if entry is Dictionary else str(entry)

func _init() -> void:
	CardDatabase.initialize()
	var records := JSON.parse_string(FileAccess.get_file_as_string(Audit)) as Dictionary
	var checks := JSON.parse_string(FileAccess.get_file_as_string(Reviews)) as Dictionary
	var revisions := JSON.parse_string(FileAccess.get_file_as_string(Revisions)) as Dictionary
	var repairs := {}
	var failed := false
	for path: String in RepairCounts:
		var batch: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not batch is Dictionary or batch.size() != RepairCounts[path]:
			push_error("Missing reviewed image repairs in " + path)
			failed = true
			continue
		repairs.merge(batch)
	for id: String in records:
		var row: Dictionary = records[id]
		var actual := Prints.printed_flavor(id)
		if Prints.printed_title(id) != row.title or actual != (row.text if row.text else row.get("empty", row.note)):
			push_error("Printed text differs for %s (%s), %s | %s" % [id, Prints.printed_title(id), row.text, actual])
			failed = true
		var print_path := "res://archive/" + id + ".webp"
		if not FileAccess.file_exists(print_path):
			push_error("Unresolved reviewed ID " + id)
			failed = true
		else:
			# 最新的原件导入清单记录新版扫描。印刷题名与小字仍与逐卡校读核对。
			var expected: String = _repair_hash(repairs[id],"archive") if repairs.has(id) else row.get("archive_sha256", "")
			if FileAccess.get_sha256(print_path) != expected:
				push_error("Review the new scan and its caption for " + id)
				failed = true
	for id: String in repairs:
		var row: Dictionary = repairs[id]
		if row.token != revisions.get(id, ""):
			push_error("Missing current repair token for " + id)
			failed = true
		for folder: String in ["archive", "thumbs"]:
			var path := "res://" + folder + "/" + id + ".webp"
			if not FileAccess.file_exists(path) or FileAccess.get_sha256(path) != _repair_hash(row,folder):
				push_error("Image bytes differ from the repair manifest for %s/%s" % [folder,id])
				failed = true
	for id: String in revisions:
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		for folder: String in ["archive", "thumbs"]:
			digest.update(FileAccess.get_file_as_bytes("res://" + folder + "/" + id + ".webp"))
		var token: String = revisions[id]
		var reviewed: bool = repairs.has(id) or Prints.notes(id).get("recovered",false)
		if digest.finish().hex_encode().left(8) != token or not reviewed or Prints.Scans.web_filename(id) != id.uri_encode()+".webp?v="+token:
			push_error("Mismatched revision for " + id)
			failed = true
	for art: String in Credits.all():
		if str(checks.get(art, "")).is_empty():
			push_error("Missing review for " + art)
			failed = true
		for record: Dictionary in Credits.entries(art):
			if not record.id.is_empty() and not records.has(record.id):
				push_error("Unreviewed print " + record.id)
				failed = true
	if records.size() < 649 or Credits.all().size() != checks.size():
		push_error("Missing print reviews or painting credits")
		failed = true
	if not failed:
		print("PASS %d print readings, %d recovered versions and %d paintings" % [records.size(), revisions.size(), checks.size()])
	quit(1 if failed else 0)
