class_name ExitButton extends Button

## 视口右上角的“退出”按钮：把焦点还给代码编辑器，继续写规则。
## 焦点回到编辑器后 KeysUnit 会屏蔽按键，角色不会被打字带着跑。
##
## 场景约定：CodeEditor 在 code_editor 组里。


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	AudioManager.play(AudioManager.Sound.UiClick, -8.0)
	var editor := get_tree().get_first_node_in_group("code_editor") as CodeEditor
	if editor == null:
		return
	# IDE 收起来的时候代码区看不见，焦点也没处给：先把窗口放回来，它自己会把焦点交给编辑器
	var ide := get_tree().get_first_node_in_group("ide_window") as IDEWindow
	if ide != null and not ide.is_open():
		ide.open()
		return
	editor.grab_focus()
