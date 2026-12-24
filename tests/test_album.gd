extends SceneTree

const Home := preload("res://scenes/Home.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var local_path: String = Home._album_path_for_profile("")
	var profile_a: String = Home._album_path_for_profile("0123456789abcdef0123456789abcdef")
	var profile_b: String = Home._album_path_for_profile("fedcba9876543210fedcba9876543210")
	_check(local_path == "user://album.cfg", "匿名收藏沿用私版收藏文件名")
	_check(profile_a != profile_b and profile_a.ends_with("0123456789abcdef0123456789abcdef.cfg"), "不同账号收藏文件相互隔离")
	_check(Home._album_path_for_profile("bad-id") == local_path, "无效账号 ID 回退到匿名收藏")

	var home := Home.new()
	home.album_path = "user://test_album_reset.cfg"
	root.add_child(home)
	var album_abs := ProjectSettings.globalize_path(home.album_path)
	if FileAccess.file_exists(home.album_path):
		DirAccess.remove_absolute(album_abs)
	var decks_abs := ProjectSettings.globalize_path("user://decks")
	DirAccess.make_dir_recursive_absolute(decks_abs)
	var deck_path := decks_abs.path_join("album-reset-keep.json")
	var deck_data := {"name":"album-reset-keep","main":["M1-01"],"extra":["M1-144"]}
	var deck_file := FileAccess.open(deck_path, FileAccess.WRITE)
	deck_file.store_string(JSON.stringify(deck_data))
	deck_file.close()

	home.album.set_value("owned", "M1-01", 2)
	home.album.set_value("owned", "M8-01", 1)
	_check(home.album.save(home.album_path) == OK, "测试收藏成功写入隔离文件")
	home.count = Label.new()
	home.add_child(home.count)
	home.results = HBoxContainer.new()
	home.add_child(home.results)
	home._display([])
	await process_frame
	home._confirm_reset_album()
	var dialog := home.get_child(home.get_child_count()-1) as ConfirmationDialog
	_check(dialog != null and FileAccess.file_exists(home.album_path), "弹出确认框时保留收藏文件")
	if dialog != null:
		dialog.hide()
		dialog.canceled.emit()
		dialog.queue_free()
	_check(FileAccess.file_exists(home.album_path), "取消重置保留收藏")
	var cancel_check := ConfigFile.new()
	_check(cancel_check.load(home.album_path) == OK and cancel_check.get_value("owned","M1-01",0) == 2 and cancel_check.get_value("owned","M8-01",0) == 1, "取消后两项收藏均保留")
	_check(FileAccess.file_exists(deck_path), "取消重置保留已保存卡组")

	await process_frame
	home._confirm_reset_album()
	dialog = home.get_child(-1) as ConfirmationDialog
	if dialog != null:
		dialog.confirmed.emit()
	_check(not FileAccess.file_exists(home.album_path), "确认重置删除当前收藏文件")
	_check(not home.album.has_section("owned"), "确认重置清空内存收藏")
	_check(home.count.text == "映界收藏    ·    已收集 0 种", "确认重置刷新收藏计数")
	_check(FileAccess.file_exists(deck_path), "确认重置不影响已保存卡组")
	var saved_deck := JSON.parse_string(FileAccess.get_file_as_string(deck_path)) as Dictionary
	_check(saved_deck.get("main",[]) == ["M1-01"] and saved_deck.get("extra",[]) == ["M1-144"], "已保存卡组内容保持不变")

	if FileAccess.file_exists(deck_path):
		DirAccess.remove_absolute(deck_path)
	home.queue_free()
	await process_frame
	await process_frame
	quit(0)

func _check(condition: bool, title: String) -> void:
	if condition:
		print("PASS: " + title)
	else:
		printerr("FAIL: " + title)
		quit(1)
