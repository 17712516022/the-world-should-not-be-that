class_name CompileButton extends Button

## 菜单栏里的“编译”按钮。
## 先编译检查：有错误就留在编辑器里，光标跳到第一条出错的位置，按键不进视口；
## 全部通过才把规则应用到关卡碰撞体上，然后交出焦点——没有控件持有焦点时
## KeysUnit 才不屏蔽按键，子视口里的角色就能动了。
##
## 场景约定：CodeEditor 在 code_editor 组里，关卡根节点在 level 组里。

var _runner: CodeRunner


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_on_pressed)


func _on_pressed() -> void:
	var editor := get_tree().get_first_node_in_group("code_editor") as CodeEditor
	var level := get_tree().get_first_node_in_group("level")

	if editor == null:
		push_warning("编译失败：找不到代码编辑器（code_editor 组）")
		return

	if level == null:
		editor.show_message("编译失败：找不到关卡（level 组）")
		return

	if _runner == null:
		_runner = CodeRunner.new()
		add_child(_runner)

	var result := _runner.run(editor.text, level)
	var errors: Array = result["errors"]

	if not result["ok"]:
		var first: Dictionary = errors[0]
		editor.show_message(_describe(first, errors.size()))
		editor.goto_line(first["line"], first["column"])
		return

	editor.show_message("编译通过，应用了 %d 条规则" % (result["assignments"] as Array).size())
	editor.release_focus()


func _describe(first: Dictionary, error_count: int) -> String:
	var suffix := "" if error_count == 1 else "（共 %d 处错误）" % error_count
	return "编译失败：第 %d 行第 %d 列：%s%s" % [first["line"], first["column"], first["message"], suffix]
