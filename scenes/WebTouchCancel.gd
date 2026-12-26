extends Node
## Web 模板把 touchcancel 和 touchend 都传成松手。先记下浏览器取消的手指，
## 在视口分发触摸之前恢复 canceled，避免把系统中断当成放牌或点击。

const HOST_FLAG := &"_web_touch_cancel"

var _callback: JavaScriptObject
var _canceled: Dictionary = {}

static func install(host: Node) -> void:
	if OS.has_feature("web"):
		_mount.call_deferred(host)

static func _mount(host: Node) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree() or host.has_meta(HOST_FLAG):
		return
	var guard := new()
	guard.name = "WebTouchCancel"
	host.set_meta(HOST_FLAG, true)
	host.tree_exiting.connect(guard._detach.bind(host), CONNECT_ONE_SHOT)
	# 输入按树的逆序分发。在视口末尾接收，使场景内后挂的面板也能看到取消标记。
	host.get_viewport().add_child(guard, false, Node.INTERNAL_MODE_BACK)

func _enter_tree() -> void:
	_callback = JavaScriptBridge.create_callback(_capture)
	JavaScriptBridge.get_interface("window").addEventListener("touchcancel", _callback, true)

func _capture(args: Array) -> void:
	var event: JavaScriptObject = args[0]
	if str(event.target.tagName) != "CANVAS":
		return
	var touches: JavaScriptObject = event.changedTouches
	for index in int(touches.length):
		_canceled[int(touches.item(index).identifier)] = true

func _input(event: InputEvent) -> void:
	if _canceled.is_empty():
		return
	if event is InputEventScreenTouch and not event.pressed and _canceled.erase(event.index):
		event.canceled = true
	elif event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION \
			and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		# 合成鼠标松手先到。BaseButton 不检查 canceled，要在它发出 pressed 前取消按下态。
		event.canceled = true
		var button := get_viewport().gui_get_hovered_control() as BaseButton
		if button and not button.disabled and button.action_mode == BaseButton.ACTION_MODE_BUTTON_RELEASE:
			button.disabled = true
			button.disabled = false

func _detach(host: Node) -> void:
	host.remove_meta(HOST_FLAG)
	set_process_input(false)
	_unbind()
	queue_free()

func _exit_tree() -> void:
	_unbind()

func _unbind() -> void:
	if _callback:
		JavaScriptBridge.get_interface("window").removeEventListener("touchcancel", _callback, true)
		_callback = null
	_canceled.clear()
