extends SceneTree
## All illustrated files are expected on disk for this test. No player progress is changed.

const Lobby := preload("res://scenes/Home.tscn")
const Gallery := preload("res://scenes/ArtGallery.gd")
const Display := preload("res://scenes/BoxDisplay.gd")
const Credits := preload("res://scenes/ArtCredits.gd")
const Prints := preload("res://scenes/PrintShowcase.gd")
const Art := preload("res://scenes/Illustration.gd")
const DuelArt := preload("res://scenes/DuelArt.gd")
const Scan := preload("res://scenes/ScanArt.gd")
var _failed := false

func _init() -> void:
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		push_error(why)
		_failed = true

func _press(action: StringName) -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = down
		root.push_input(ev, true)

func _archive() -> void:
	var found := 0
	for family: String in DirAccess.get_directories_at(Art.BASE):
		for file: String in DirAccess.get_files_at(Art.BASE + family):
			if file.ends_with(".webp"):
				var key := family + "/" + file.get_basename()
				_check(not Credits.entries(key).is_empty(), "identity missing " + key)
				found += 1
	_check(found >= 106 and found == Credits.all().size(), "illustration count")
	for key: String in Credits.all():
		_check(FileAccess.file_exists(Art.BASE + key + ".webp"), key + " file")
		for item: Dictionary in Credits.entries(key):
			_check(not item.who.is_empty() and not item.where.is_empty() and not item.detail.is_empty(), key)
			if item.id:
				_check(FileAccess.file_exists("res://archive/" + item.id + ".webp"), item.id + " print")
				_check(Credits.for_card(key, item.id).contains(item.who), key + " " + item.id)
	_check(Credits.for_card("heroes/rebel", "M1-79").contains("业火"), "distant armor")
	_check(Credits.for_card("boxes/first", "SS-09").contains("盒顶"), "first anniversary lid")
	_check(Credits.for_card("boxes/goddess", "SD-01").contains("盒顶"), "linked lid")
	_check(Credits.for_card("boxes/sd", "SS-09").is_empty(), "a different series")
	_check(Credits.for_card("boxes/m10", "M10-52").contains("盒顶"), "M10 lid")
	_check(Credits.for_card("boxes/m12", "M12-48").contains("未见署名"), "unnamed animal")
	_check(Prints.printed_title("S8-71").contains("埃及艳后"), "original S8")
	_check(Prints.printed_title("S8-71v1").contains("王者之剑"), "alternate S8")
	_check(Prints.printed_flavor("S8-71").contains("政治"), "S8 text")
	_check(Prints.printed_flavor("S8-71v1").contains("命令"), "S8 alternate text")
	_check(CardDatabase.get_card("S8-71").card_name.contains("王者之剑"), "rules unaffected")
	_check(Prints.printed_flavor("M1-94").contains("踏血"), "old spelling")
	_check(Prints.printed_flavor("M9-45").contains("岩石"), "gargoyle")
	_check(Prints.printed_flavor("M1-147").contains("补图"), "anniversary unknown edition")
	_check(Prints.printed_flavor("M1-10").contains("未见"), "unprinted text")
	_check(Prints.printed_title("M6-68").contains("女王") and Prints.printed_flavor("M6-68").contains("罪状"), "Japanese SP")
	_check(Prints.printed_flavor("M6-68v1").contains("安桃丝"), "Chinese UR")
	_check(Prints.printed_title("S8-78") == "大法师—梅林" and Prints.printed_title("S8-78v1") == "樱花剑客", "Merlin")
	_check(Prints.printed_title("S8-80").ends_with("加雷思") and Prints.printed_title("S8-80v1") == "古柏巨像", "Gareth")
	_check(Scan.web_filename("M6-68").begins_with("M6-68.webp?v=") and Scan.web_filename("M6-68v1") == "M6-68v1.webp", "web revision")
	var scan := TextureRect.new()
	root.add_child(scan)
	for source: String in DuelArt.Index.DATA_ART:
		var expected := DuelArt.Index.deck_art_id(source)
		var card := CardDatabase.get_card(source)
		_check(card != null and CardDatabase.get_card(expected) != null, "both print ids present " + source)
		_check(DuelArt.get_art_texture(card) != null and DuelArt.get_art_texture(card) == CardDatabase.get_art_texture(CardDatabase.get_card(expected)), "match " + expected)
		DuelArt.render(scan, source, true)
		_check(scan.get_meta(&"scan") == expected and scan.texture != null, "mapped thumb " + source)
		Prints.render_card(scan, source)
		_check(scan.get_meta(&"scan") == source and scan.texture != null and card.id == source, "unmapped album " + source)
	scan.free()

func _cases(host: Control) -> void:
	_check(Display.open(host, "absent") == null, "unavailable case")
	var panel := Display.open(host, "M9") as Display
	await process_frame
	await process_frame
	_check(Display.open(host, "M9") == null, "only one viewer")
	for series: String in Display.SETS:
		_check(panel._case.series == series and panel._series == series, series + " turn")
		_check(panel._case.front != null and panel._case.lid != null, series + " textures")
		_check(not panel._flat.disabled and panel._card_bar.get_child_count() >= 3, series + " card lineup")
		_check(not panel._timer.time_left > 0, series + " loader stopped")
		panel._flat.pressed.emit()
		_check(panel._case.flat and panel._reset.disabled, series + " inspect")
		panel._flat.pressed.emit()
		if series != "SD":
			_check(panel._top.visible and not panel._top.disabled, series + " lid action")
			panel._top.pressed.emit()
			_check(panel._case.on_lid and panel._case._spread == -1.0, series + " upright lid")
			panel._flat.pressed.emit()
			_check(not panel._case.on_lid and panel._case._spread == 1.0, series + " lid to full front")
			panel._flat.pressed.emit()
		else:
			_check(not panel._top.visible, "no fictitious lid for the panorama")
		var start := panel._case.pose
		var origin := panel._case.get_global_rect().get_center()
		var event := InputEventScreenTouch.new()
		event.index = 2
		event.position = origin
		event.pressed = true
		root.push_input(event, true)
		var drag := InputEventScreenDrag.new()
		drag.index = 2
		drag.position = origin + Vector2(-140, 125)
		root.push_input(drag, true)
		event.pressed = false
		event.position = drag.position
		root.push_input(event, true)
		_check(not panel._case.pose.is_equal_approx(start) and panel._case._finger == -1, series + " drag")
		panel._reset.pressed.emit()
		_check(panel._case.pose.is_equal_approx(Display.DisplayCase.REST), series + " reset")
		if series == "ANN":
			panel._mate.pressed.emit()
			_check(panel._series == "FIRST" and panel._mate.visible, "first anniversary")
			panel._mate.pressed.emit()
			_check(panel._series == "ANN", "second anniversary")
		if series == "SD":
			_check(panel._case.front == panel._case.lid and panel._mate.visible, "SD panorama")
			panel._mate.pressed.emit()
			_check(panel._series == "GODDESS" and panel._mate.visible, "SD parent")
			panel._mate.pressed.emit()
			_check(panel._series == "SD" and panel._focus.size() == 10, "SD linked display")
		var link := panel._card_bar.get_child(0) as Button
		link.pressed.emit()
		await process_frame
		var proof := panel.get_node("PrintShowcase") as Prints
		_check(proof._credit.visible and proof._scan.texture != null, series + " annotated reference")
		_press(&"ui_right")
		_check(panel._series == series, "underlying case changed")
		_press(&"ui_cancel")
		await process_frame
		_press(&"ui_right")
		await process_frame
	_check(panel._series == "M9", "case wrap")
	_press(&"ui_cancel")
	await process_frame

func _run() -> void:
	GameSettings.set_val("reduce_motion", true, false)
	GameSettings.set_val("lobby_landscape", false, false)
	var home := Lobby.instantiate()
	root.add_child(home)
	await process_frame
	await process_frame
	_archive()
	for id: String in home.STUDIES:
		GameSettings.set_val("theme_id", id, false)
		for scene: bool in [false, true]:
			GameSettings.set_val("lobby_landscape", scene, false)
			await process_frame
			await process_frame
			var key := ("realms/" if scene else "heroes/") + id
			_check(home._art.current_key == key and home._art._current.texture != null, key)
			_check(home._theme_menu.badge != null and home._theme_menu.mark == id, id + " crest")
			_check(not home._art._motes.visible and home._art._old.texture == null, "reduced motion")
			home._view_button.pressed.emit()
			_check(not home._safe.visible and not home._art._shade.visible, "clean artwork")
			_press(&"ui_cancel")
			_check(home._safe.visible, "leave clean view")
			home._info.pressed.emit()
			await process_frame
			var viewer := home.get_node("PrintShowcase") as Prints
			_check(viewer._scan.texture != null and viewer._credit.visible, key + " original print")
			_press(&"ui_cancel")
			await process_frame
			_check(not home.has_node("PrintShowcase"), key + " close")
	await _cases(home)
	home._open_gallery()
	var gallery := home.get_node("ArtGallery") as Gallery
	_check(gallery.paused and not gallery.artwork.animation.is_running(), "CB-01 starts paused")
	gallery._toggle.pressed.emit()
	_check(gallery.artwork.animation.is_running(), "explicitly play CB-01")
	gallery._entry.pressed.emit()
	await process_frame
	_check(not gallery.artwork.animation.is_running(), "album pauses animation")
	for i in Gallery.PAGES.size():
		_check(gallery._picture.texture != null and gallery._picture.texture.get_height() >= 900, "full image %d" % i)
		_check(gallery._caption.text.contains("2025") == (i >= 3), "edition %d" % i)
		gallery._show_page(1)
	_check(gallery._page == 0, "album wraps")
	gallery._switch_series()
	_check(gallery._caption.text.contains("C1-01"), "bloodline jump")
	_press(&"ui_cancel")
	await process_frame
	_check(gallery.artwork.animation.is_running() and gallery._entry.has_focus(), "resume from album")
	gallery._diy_entry.pressed.emit()
	await process_frame
	_check(not gallery._album.get_node("Navigation/Series").visible, "DIY isolated")
	for i in 5:
		var code := "SP-%d" % (162 + i)
		_check(gallery._picture.texture.resource_path.ends_with("/diy_wxg/" + code + ".jpg"), code)
		_check(gallery._caption.text.contains("王小刚教了一个神") and gallery._caption.text.contains("非官方"), "DIY credit " + code)
		gallery._show_page(1)
	_check(gallery._caption.text.contains("SP-162"), "DIY wraps")
	gallery._show_page(-1)
	_check(gallery._caption.text.contains("虎牢关"), "DIY reverse")
	gallery._leave_album()
	_check(gallery._diy_entry.has_focus(), "DIY focus")
	gallery._entry.pressed.emit()
	_check(gallery._caption.text.contains("C1-01") and gallery._album.get_node("Navigation/Series").visible, "restore album")
	gallery._leave_album()
	gallery._open_card("CB-01")
	_check(not gallery.artwork.animation.is_running(), "pause under reference")
	_press(&"ui_cancel")
	await process_frame
	_check(gallery.artwork.animation.is_running(), "resume after return")
	_press(&"ui_cancel")
	await process_frame
	GameSettings.set_val("reduce_motion", false, false)
	for k: String in ["genki", "rebel", "mecha", "samsara"]:
		GameSettings.set_val("theme_id", k, false)
	await create_timer(0.7).timeout
	_check(home._art.current_key == "realms/samsara" and home._art._old.texture == null, "crossfade finish")
	_check(home._art._motes.visible and Art._pixels <= Art.MAX_PIXELS, "motes and cache")
	home.queue_free()
	await process_frame
	if not _failed:
		print("PASS six themes, clean views, prints, draggable cases and joined panorama, gallery, reduced motion")
	quit(int(_failed))
