class_name CompileButton extends Button

## 菜单栏里的“编译”按钮。
## 先编译检查：有错误就留在编辑器里，光标跳到第一条出错的位置，按键不进视口；
## 全部通过才把规则应用到关卡碰撞体上，然后交出焦点——没有控件持有焦点时
## KeysUnit 才不屏蔽按键，子视口里的角色就能动了。
##
## 点下去先放一段过场（VFX/CompileVFX.gd）：扫描代码区 → 扫完才真正编译，
## 结果用红叉 / 绿勾收尾。过场只是表现，编译本身还是同步跑完的。
##
## 场景约定：CodeEditor 在 code_editor 组里，关卡根节点在 level 组里。

## 按钮左边那个播放三角。
## 不用字体里的 △：像素字体把空心三角画成 1px 阶梯描边，顶角那几格会断成
## 一坨，看着就是歪的。这里按行生成一张 7x7 的实心三角贴图交给 Button.icon，
## 由引擎负责和文字一起居中，任何字号下都是硬边、绝对对称。
const ICON_ROWS: Array[String] = [
	"#......",
	"###....",
	"#####..",
	"#######",
	"#####..",
	"###....",
	"#......",
]
## 图标和文字之间的间距
const ICON_SEPARATION := 6

var _runner: CodeRunner
var _vfx: CompileVFX
## 过场播放期间不吃第二次点击，免得动画叠在一起
var _busy: bool = false


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	_setup_icon()
	pressed.connect(_on_pressed)


## 三角贴图 + 三个状态色：图标跟着文字一起变深 / 变浅
func _setup_icon() -> void:
	icon = _make_icon_texture()
	add_theme_constant_override("h_separation", ICON_SEPARATION)
	add_theme_color_override("icon_normal_color", get_theme_color("font_color"))
	add_theme_color_override("icon_hover_color", get_theme_color("font_hover_color"))
	add_theme_color_override("icon_pressed_color", get_theme_color("font_pressed_color"))
	add_theme_color_override("icon_hover_pressed_color", get_theme_color("font_hover_pressed_color"))
	add_theme_color_override("icon_disabled_color", get_theme_color("font_disabled_color"))


## 按 ICON_ROWS 拼贴图：白色像素 + 透明背景，颜色交给 icon_*_color 乘上去
func _make_icon_texture() -> ImageTexture:
	var width := ICON_ROWS[0].length()
	var height := ICON_ROWS.size()
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y in height:
		var row: String = ICON_ROWS[y]
		for x in width:
			if row[x] == "#":
				image.set_pixel(x, y, Color.WHITE)
	return ImageTexture.create_from_image(image)


func _on_pressed() -> void:
	if _busy:
		return
	AudioManager.play(AudioManager.Sound.UiClick, -6.0)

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

	_busy = true
	var vfx := _ensure_vfx(editor)

	# 先把代码区扫一遍，扫完再出结果；没有这一层时直接编译
	if vfx != null:
		await vfx.play_scan()
		if not is_instance_valid(editor) or not is_instance_valid(_runner):
			_busy = false
			return

	var result := _runner.run(editor.text, level)
	var errors: Array = result["errors"]

	if not result["ok"]:
		var first: Dictionary = errors[0]
		editor.show_message(_describe(first, errors.size()))
		editor.goto_line(first["line"], first["column"])
		AudioManager.play(AudioManager.Sound.CompileFail, -2.0)
		if vfx != null:
			await vfx.play_error()
		_busy = false
		return

	editor.show_message("编译通过，应用了 %d 条规则" % (result["assignments"] as Array).size())
	editor.release_focus()
	AudioManager.play(AudioManager.Sound.CompileSuccess, -2.0)
	if vfx != null:
		await vfx.play_success()
	_busy = false


func _ensure_vfx(editor: Control) -> CompileVFX:
	if is_instance_valid(_vfx) and _vfx.is_inside_tree():
		return _vfx
	_vfx = CompileVFX.spawn(editor)
	return _vfx


func _describe(first: Dictionary, error_count: int) -> String:
	var suffix := "" if error_count == 1 else "（共 %d 处错误）" % error_count
	return "编译失败：第 %d 行第 %d 列：%s%s" % [first["line"], first["column"], first["message"], suffix]
