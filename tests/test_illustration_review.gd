extends SceneTree
## Compare the read-only album against the reviewed text. No profile is loaded.
const Prints := preload("res://scenes/PrintShowcase.gd")
const Credits := preload("res://scenes/ArtCredits.gd")
const Revisions := "res://data/cards/recovered_images.json"
const Audit := "res://docs/cards/illustration_audit.json"
const Reviews := "res://docs/design/art_checks.json"

func _init() -> void:
	CardDatabase.initialize()
	var records := JSON.parse_string(FileAccess.get_file_as_string(Audit)) as Dictionary
	var checks := JSON.parse_string(FileAccess.get_file_as_string(Reviews)) as Dictionary
	var revisions := JSON.parse_string(FileAccess.get_file_as_string(Revisions)) as Dictionary
	var failed := false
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
		elif FileAccess.get_sha256(print_path) != row.get("archive_sha256", ""):
			push_error("Review the new scan and its caption for " + id)
			failed = true
	for id: String in revisions:
		var digest := HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		for folder: String in ["archive", "thumbs"]:
			digest.update(FileAccess.get_file_as_bytes("res://" + folder + "/" + id + ".webp"))
		if digest.finish().hex_encode().left(8) != revisions[id] or not Prints.notes(id).get("recovered", false):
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
