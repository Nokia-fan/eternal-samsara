extends SceneTree
## Read all spreads and follow their physical-card links. Run from a local checkout.

const Book := preload("res://scenes/WorldReader.gd")
const Prints := preload("res://scenes/PrintShowcase.gd")
const Credits := preload("res://scenes/ArtCredits.gd")
const Art := preload("res://scenes/Illustration.gd")
var _failed := false

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, detail: String) -> void:
	if not ok:
		_failed = true
		push_error(detail)

func _key(action: StringName) -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		root.push_input(ev, true)

func _touch(point: Vector2, pressed: bool, canceled: bool = false) -> void:
	var finger := InputEventScreenTouch.new()
	finger.index = 1
	finger.position = point
	finger.pressed = pressed
	finger.canceled = canceled
	root.push_input(finger, true)

func _inspect_page(book: Book, index: int, ids: Dictionary) -> void:
	book._open_page(index)
	await process_frame
	await process_frame
	var page: Dictionary = book._pages[index]
	var id: String = page.id
	_check(book._heading.text == page.title and not book._note.text.is_empty(), id + " prose")
	_check(book._painting.texture != null and not book._view_btn.disabled, id + " picture")
	_check(book._painting.get_meta("illustration_key") == page.art, id + " picture key")
	_check(book._cards.get_child_count() == page.cards.size(), id + " card count")
	_check(book._scroll.get_global_rect().end.y <= book._series.global_position.y + 1, id + " text bounds")
	_check(book._cards.get_global_rect().end.x < book._prev_btn.global_position.x, id + " footer bounds")
	for card_id: String in page.cards:
		ids[card_id] = true
		var link := book._cards.get_node(card_id) as Button
		_check(link != null and link.tooltip_text.begins_with(card_id), id + " " + card_id)
		var face := link.get_child(0) as TextureRect
		_check(face.texture != null and face.get_meta("scan") == card_id, card_id + " thumb")
	book._credit_btn.pressed.emit()
	await process_frame
	_check(book._credit_mode and book._body.text.contains(Credits.entries(page.art)[0].who), id + " cast")
	for card_id: String in Credits.references(page.art):
		_check(book._cards.has_node(card_id), id + " extra reference " + card_id)
	_check(book._cards.get_global_rect().end.x < book._prev_btn.global_position.x, id + " extended footer")
	book._credit_btn.pressed.emit()
	book._view_btn.pressed.emit()
	_check(book._view.visible and not book._controls.visible, id + " clean view")
	_check(book._painting.material == null and book._painting.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED, id + " no crop")
	_key(&"ui_cancel")
	_check(not book._view.visible and book._controls.visible, id + " restore")

func _run() -> void:
	GameSettings.set_val("reduce_motion", true, false)
	var host := Control.new()
	root.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var book := Book.open(host, "dijie") as Book
	await process_frame
	await process_frame
	_check(book._pages.size() == 36 and book._pages[book._page].id == "dijie", "contents and start spread")
	_check(Book.open(host) == book, "duplicate book")
	var start := book._page
	var button := book._cards.get_node("M10-52") as Button
	button.pressed.emit()
	await process_frame
	var viewer := book.get_node("PrintShowcase") as Prints
	_check(viewer._credit.text.contains("地劫") and viewer._scan.texture != null, "M10-52 identity")
	_key(&"ui_right")
	_check(book._page == start and viewer._scan.get_meta("scan") != "M10-52", "modal focus")
	_key(&"ui_cancel")
	await process_frame
	_check(not book.has_node("PrintShowcase") and not book.is_queued_for_deletion(), "close only print")
	book._toc_btn.pressed.emit()
	_check(book._toc.visible and book._toc_links.size() == book._pages.size(), "contents")
	await process_frame
	await process_frame
	var bounds := book._toc.get_global_rect().grow(1)
	for link: Button in book._toc_links:
		_check(bounds.encloses(link.get_global_rect()), link.name + " contents bounds")
		_check(link.size.x >= book._target and link.size.y >= book._target, link.name + " touch area")
	var banners := book.find_child("Banners", true, false) as Button
	banners.pressed.emit()
	await process_frame
	var history := book.get_node("PrintShowcase") as Prints
	_check(history._ids.size() == 9, "official banners")
	for id: String in ["M7-31", "S13-A04", "M8-55", "M10-59", "M11-49", "M9-14", "M10-49", "M4-98", "M12-33"]:
		_check(history._scan.get_meta("scan") == id and history._scan.texture != null, id + " banner print")
		_check(history._credit.text.contains("旧官网题图"), id + " banner source")
		_key(&"ui_right")
	_key(&"ui_cancel")
	await process_frame
	_check(book._toc.visible and book._page == start, "return to contents")
	book._toc_links[0].pressed.emit()
	await process_frame
	_check(book._page == 0 and not book._toc.visible, "jump to first page")
	_key(&"ui_left")
	_check(book._page == book._pages.size() - 1, "wrap back")
	_key(&"ui_right")
	var before := Input.is_emulating_mouse_from_touch()
	Input.set_emulate_mouse_from_touch(false)
	var a := book.size * Vector2(0.85, 0.42)
	var b := book.size * Vector2(0.59, 0.47)
	_touch(a, true)
	_touch(b, false, true)
	_check(book._page == 0, "canceled swipe")
	_touch(a, true)
	_touch(b, false)
	_check(book._page == 1, "one swipe moves one spread")
	_touch(a, true)
	_touch(a + Vector2(-24, 150), false)
	_check(book._page == 1, "scroll does not turn the page")
	Input.set_emulate_mouse_from_touch(before)
	var ids := {}
	for i in book._pages.size():
		await _inspect_page(book, i, ids)
	_check(ids.size() >= 181, "reference coverage")
	_check(not book._previous.texture and book._prose.modulate.a == 1.0, "reduced motion")
	_check(Art._pixels <= Art.MAX_PIXELS, "texture budget")
	book._close()
	await process_frame
	GameSettings.set_val("reduce_motion", false, false)
	var moving := Book.open(host) as Book
	for i: int in [1, 6, 4, 3, 9]:
		moving._open_page(i)
	await create_timer(0.65).timeout
	_check(moving._painting.modulate.a == 1 and moving._previous.texture == null, "interrupted transition released")
	_check(moving._painting.get_meta("illustration_key") == moving._pages[9].art, "last requested page wins")
	host.queue_free()
	await process_frame
	if not _failed:
		print("PASS world reader / 36 spreads / %s different prints / native swipe and transitions" % ids.size())
	quit(int(_failed))
