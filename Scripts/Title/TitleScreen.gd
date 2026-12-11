extends Control

## 标题场景：左边是 IDE 的代码区，右边是子视口里的“实时预览”。
## 开场先把标题写成几条规则（逐字打出），然后淡入右边的大字；
## 上下键选 开始游戏 / 退出，Enter 确认。开始先走一遍扫描线 + 绿光，
## 再换到 Scene/test.tscn（游戏本体）。

const GAME_SCENE := "res://Scene/test.tscn"

## 关卡表：继续游戏时要在代码区打出「第 N 关：名字」，只读它的 TITLES
const FLOW := preload("res://Scripts/LevelFlow.gd")

## 代码区打字速度（字符 / 秒）和换行后的停顿
const CHARS_PER_SECOND := 130.0
const LINE_PAUSE := 0.05
const BOOT_DELAY := 0.18
## 打到多少比例时右边的大字开始出现
const TITLE_REVEAL_AT := 0.55

const COLOR_CREAM := Color(0.921569, 0.929412, 0.913725, 1.0)
const COLOR_MINT := Color(0.478431, 0.831373, 0.494118, 1.0)

const CODE_LINES : Array[String] = [
	"# 这个世界不应该是这样的",
	"# 渲染层与碰撞层未对齐",
	"World.collision.enabled = false",
	"Title.collision.position_x += 8",
	"Title.collision.position_y -= 6",
	"Player.collision.one_way = true",
	"Exit.collision.scale_x = 2",
]

## 菜单的选中态交给素材主题（Theme/onebit_ui_panels.tres 的 MenuButton 变体）：
## 常态是 1px 细框，悬停是斜纹填充，选中是实心奶油白 —— 三张都是从 1-bit 素材包里切的，
## 不再用代码画箭头图标。

@onready var code : CodeEdit = %Code
@onready var cursor : ColorRect = %Cursor
@onready var sidebar : PanelContainer = %Sidebar
@onready var status_text : Label = %StatusText
@onready var meta_host : Label = %MetaHost
@onready var remote_label : Label = %RemoteLabel
@onready var win_close : PanelContainer = %WinClose
@onready var menu_continue : Button = %MenuContinue
@onready var menu_start : Button = %MenuStart
@onready var menu_levels : Button = %MenuLevels
@onready var menu_quit : Button = %MenuQuit
@onready var level_select : LevelSelect = %LevelSelect
@onready var overlay = %Overlay
@onready var scan : ColorRect = %Scan
@onready var flash : ColorRect = %Flash
@onready var fade : ColorRect = %Fade
## 右边那块「实时预览」子视口：选关面板打开时它整块被盖住，要先把渲染停掉
@onready var header_preview : SubViewport = $Preview/ViewportFrame/SubViewport

var _full_code := ""
var _shown := 0
var _type_acc := 0.0
var _line_pause := 0.0
var _elapsed := 0.0
var _blink := 0.0
var _booting := true
var _ready_to_start := false
var _title_shown := false
var _starting := false
var _menu_index := 0
var _menu_buttons : Array[Button] = []


## 只给标题这几行服务的小着色器：对象 / 属性 / 运算符 / 数字 / 注释
class RulesHighlighter extends SyntaxHighlighter:
	const C_OBJECT := Color(0.922, 0.929, 0.914)
	const C_PROPERTY := Color(0.851, 0.522, 0.549)
	const C_OPERATOR := Color(0.62, 0.65, 0.61)
	const C_COMMENT := Color(0.38, 0.48, 0.38)
	const C_NUMBER := Color(0.72, 0.82, 0.66)

	var editor : CodeEdit

	func _get_line_syntax_highlighting(line : int) -> Dictionary:
		if not is_instance_valid(editor):
			return {}
		return _colorize(editor.get_line(line))

	func _colorize(line : String) -> Dictionary:
		var colors := {}
		if line.strip_edges().begins_with("#"):
			colors[0] = {"color": C_COMMENT}
			return colors

		var i := 0
		var n := line.length()
		while i < n:
			var c := line[i]
			if c == " " or c == "\t":
				i += 1
			elif c == "#":
				colors[i] = {"color": C_COMMENT}
				break
			elif c.is_valid_int():
				var number_start := i
				while i < n and (line[i].is_valid_int() or line[i] == "."):
					i += 1
				colors[number_start] = {"color": C_NUMBER}
			elif c == "_" or c.is_valid_identifier():
				var starts : Array[int] = []
				var words : Array[String] = []
				while i < n:
					var segment_start := i
					while i < n and (line[i] == "_" or line[i].is_valid_int() or line[i].is_valid_identifier()):
						i += 1
					words.append(line.substr(segment_start, i - segment_start))
					starts.append(segment_start)
					if i < n and line[i] == ".":
						colors[i] = {"color": C_OPERATOR}
						i += 1
						continue
					break
				for k in words.size():
					var color := C_OBJECT
					if k == 2:
						color = C_PROPERTY
					colors[starts[k]] = {"color": color}
				if words.size() == 1 and (words[0] == "true" or words[0] == "false"):
					colors[starts[0]] = {"color": C_NUMBER}
			elif c == "=" or c == "+" or c == "-" or c == "*" or c == "/" or c == "%" or c == "(" or c == ")":
				colors[i] = {"color": C_OPERATOR}
				i += 1
			else:
				i += 1
		return colors


func _ready() -> void:
	# 标题曲：autoload 启动时已经放过一遍，这里再叫一次只是保证从关卡回来时切得回来
	AudioManager.play_title_bgm()
	_full_code = "\n".join(CODE_LINES)
	code.text = ""
	_setup_highlighter()

	# 有存档才有「继续游戏」：没存档时连按钮一起藏掉，上下键只在剩下的项里绕
	_menu_buttons.clear()
	if SaveManager.has_save():
		_menu_buttons.append(menu_continue)
	else:
		menu_continue.visible = false
	_menu_buttons.append(menu_start)
	_menu_buttons.append(menu_levels)
	_menu_buttons.append(menu_quit)

	for i in _menu_buttons.size():
		var button := _menu_buttons[i]
		# 选中态用按钮自己的按下状态表示，样式全部来自素材主题
		button.toggle_mode = true
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.mouse_entered.connect(_select.bind(i))
		button.pressed.connect(_activate.bind(i))
		button.disabled = true

	win_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	win_close.gui_input.connect(_on_close_input)

	# 关卡选择面板：点一格就开局，Esc / 返回收起
	level_select.level_picked.connect(_on_level_picked)
	level_select.closed.connect(_on_level_select_closed)

	# 开场：代码区先黑着，底栏和右边大字都藏着
	sidebar.modulate.a = 0.0
	overlay.modulate.a = 0.0
	meta_host.text = "远程连接：正在建立"
	remote_label.text = "连接中"
	status_text.text = "正在连接废弃项目"
	_refresh_menu()
	_refresh_cursor()


func _process(delta : float) -> void:
	_elapsed += delta
	_blink += delta

	if _booting:
		if _elapsed >= BOOT_DELAY:
			_tick_boot(delta)
		if _booting:
			status_text.text = "正在连接废弃项目" + ".".repeat(int(_elapsed * 3.0) % 4) + "  按任意键跳过"

	_refresh_cursor()


#region 开场：逐字把标题写成规则

func _tick_boot(delta : float) -> void:
	if _line_pause > 0.0:
		_line_pause = maxf(_line_pause - delta, 0.0)
		return

	_type_acc += delta * CHARS_PER_SECOND
	var steps := int(_type_acc)
	if steps <= 0:
		return
	_type_acc -= float(steps)

	var limit := _full_code.length()
	for _i in range(steps):
		if _shown >= limit:
			break
		var ch := _full_code[_shown]
		_shown += 1
		if ch == "\n":
			_line_pause = LINE_PAUSE
			break

	code.text = _full_code.substr(0, _shown)
	if code.syntax_highlighter != null:
		code.syntax_highlighter.clear_highlighting_cache()

	if not _title_shown and float(_shown) >= float(limit) * TITLE_REVEAL_AT:
		_reveal_title()

	if _shown >= limit:
		_finish_boot()


func _skip_boot() -> void:
	if not _booting:
		return
	_shown = _full_code.length()
	code.text = _full_code
	if code.syntax_highlighter != null:
		code.syntax_highlighter.clear_highlighting_cache()
	_finish_boot()


func _reveal_title() -> void:
	if _title_shown:
		return
	_title_shown = true
	var tween := create_tween()
	tween.tween_property(overlay, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _finish_boot() -> void:
	if not _booting:
		return
	_booting = false
	_ready_to_start = true
	_reveal_title()

	meta_host.text = "远程连接：已建立"
	remote_label.text = "已连接"
	status_text.text = "就绪 ・ 渲染层与碰撞层未对齐"

	var tween := create_tween()
	tween.tween_property(sidebar, "modulate:a", 1.0, 0.3)

	for button in _menu_buttons:
		button.disabled = false
	_refresh_menu()

#endregion


#region 菜单与输入

func _select(index : int) -> void:
	if _starting or _booting or not _ready_to_start:
		return
	AudioManager.play(AudioManager.Sound.UiHover, -10.0)
	if index < 0:
		index = _menu_buttons.size() - 1
	elif index >= _menu_buttons.size():
		index = 0
	_menu_index = index
	_refresh_menu()


func _activate(index : int) -> void:
	if _starting or not _ready_to_start:
		return
	AudioManager.play(AudioManager.Sound.UiConfirm, -4.0)
	_menu_index = index
	_refresh_menu()
	var button := _menu_buttons[index]
	if button == menu_continue:
		_continue_game()
	elif button == menu_levels:
		_open_level_select()
	elif button == menu_quit:
		_quit()
	else:
		_start_game()


## 「关卡选择」：面板里的格子按 LevelFlow.LEVELS 的顺序铺，默认停在存档那一关
func _open_level_select() -> void:
	# 面板几乎盖满整个右边，底下的实时预览还照常每帧重画一整屏（滚动纹样 + 走路动画），
	# 纯属白烧一个 794×720 的渲染；面板开着的时候先把它停掉，收起时再放开
	_set_header_preview_active(false)
	level_select.open(SaveManager.level_index)


## 选中某一关：当成一局新进度从这一关开始（进关时 LevelFlow 会覆盖存档）。
## 进入的"推镜"用选关面板里那块的预览画面放大到全屏，视觉上就是点进去的那一格变成了世界
func _on_level_picked(index : int) -> void:
	if _starting:
		return
	SaveManager.begin_level(index)
	_enter_game(&"pick")


## 面板收起：主菜单的选中状态没被动过，只是把标题的实时预览放回去
func _on_level_select_closed() -> void:
	_set_header_preview_active(true)


## 打开 / 收起选关面板时开关右边那块实时预览。
## 那块视口是 UPDATE_ALWAYS：被选关面板的遮罩盖住也照样每帧重画，面板开着时没有意义。
func _set_header_preview_active(active : bool) -> void:
	if not is_instance_valid(header_preview):
		return
	header_preview.render_target_update_mode = (
			SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED)


func _unhandled_input(event : InputEvent) -> void:
	if _starting:
		return
	if not (event is InputEventKey):
		return

	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return

	# 开场随便按一个键就跳完，不抢用户两秒
	if _booting:
		_skip_boot()
		get_viewport().set_input_as_handled()
		return

	# 关卡选择开着的时候，方向键 / Enter / Esc 都交给面板，主菜单不动
	if level_select.visible:
		if level_select.handle_input(event):
			get_viewport().set_input_as_handled()
		return

	if key.is_action_pressed("ui_up") or key.physical_keycode == KEY_W:
		_select(_menu_index - 1)
		get_viewport().set_input_as_handled()
	elif key.is_action_pressed("ui_down") or key.physical_keycode == KEY_S:
		_select(_menu_index + 1)
		get_viewport().set_input_as_handled()
	elif key.is_action_pressed("ui_accept"):
		_activate(_menu_index)
		get_viewport().set_input_as_handled()


## 选中态：只切换按钮的按下状态，外观（奶油白底 + 描点边、红字）由主题的
## MenuButton 变体给出，这里不碰样式和颜色
func _refresh_menu() -> void:
	for i in _menu_buttons.size():
		_menu_buttons[i].set_pressed_no_signal(i == _menu_index)

#endregion


#region 代码区光标

func _refresh_cursor() -> void:
	var line := code.get_line_count() - 1
	var column := code.get_line(line).length()
	var cell := code.get_rect_at_line_column(line, column)
	cursor.position = Vector2(code.position.x + cell.position.x, code.position.y + cell.position.y + 2.0)
	cursor.size = Vector2(8.0, 16.0)

	if _booting:
		cursor.modulate.a = 1.0
	else:
		cursor.modulate.a = 1.0 if fmod(_blink, 1.0) < 0.55 else 0.0

#endregion


#region 开始 / 继续 / 退出

## 「开始游戏」：从第 1 关重新开一局，进关时把存档覆盖成第 1 关
func _start_game() -> void:
	SaveManager.begin_new_game()
	_enter_game(&"boot")


## 「继续游戏」：从存档那一关进；没有存档时按钮不会出现在菜单里。
## 进入方式和「开始游戏」完全一样（都是编译 → 开机 → 雪花锁相），只有起点不同
func _continue_game() -> void:
	SaveManager.begin_continue()
	_enter_game()


## 三种入口的共用收尾：先播各自的「推镜」，再压黑换场。
## 换过去之后的落地（开机亮线 / 雪花 / 锁相）由 VFX/EntryTransition.gd 接——
## 那边是另一个场景，只能靠 SaveManager 带过去的入口类型来选开场。
func _enter_game(kind : StringName = &"boot") -> void:
	if _starting:
		return
	_starting = true
	# 从选关面板直接开局时，面板只是被隐藏、不会发 closed 信号；这里兜一次，
	# 免得标题的实时预览一直停在「不重画」上（下面的过场还要用它当背景）
	_set_header_preview_active(true)
	for button in _menu_buttons:
		button.disabled = true
	cursor.modulate.a = 0.0
	overlay.align_collision()

	match kind:
		&"pick":
			await _intro_pick()
		_:
			await _intro_boot()

	status_text.text = "正在进入测试场景…"
	var black := create_tween()
	black.tween_property(fade, "modulate:a", 1.0, 0.18)
	await black.finished

	_swap_to_game()


## 开始游戏：把标题这几行「规则」扫一遍、闪一下绿光——这是"编译"的语汇
func _intro_boot() -> void:
	AudioManager.play(AudioManager.Sound.TitleLaunch, -14.0)
	status_text.text = "正在编译规则，进入测试场景…"

	var mat := scan.material as ShaderMaterial
	scan.visible = true
	mat.set_shader_parameter("sweep_color", COLOR_CREAM)
	mat.set_shader_parameter("intensity", 1.0)
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("head_width", 0.018)
	mat.set_shader_parameter("trail", 0.5)

	var sweep := create_tween()
	sweep.tween_method(_set_scan_progress, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await sweep.finished

	var trail := create_tween()
	trail.tween_method(_set_scan_intensity, 1.0, 0.0, 0.16)
	await trail.finished
	scan.visible = false

	_play_flash()
	await get_tree().create_timer(0.3).timeout


## 关卡选择：选中的那一关已经在预览框里渲染好了，直接把它放大到全屏
func _intro_pick() -> void:
	AudioManager.play(AudioManager.Sound.UiConfirm, -10.0)
	var index := clampi(SaveManager.level_index, 0, FLOW.TITLES.size() - 1)
	status_text.text = "载入第 %d 关…" % (index + 1)
	await _expand_preview(level_select.preview_frame, level_select.preview_viewport, 0.34)


## 把一块子视口里正在渲染的画面抓成一帧，铺到它当时所在的位置，再放大到全屏。
## 跨场景带不走实时画面，所以"推镜"的收尾用一张贴图来做。
func _expand_preview(frame : Control, viewport : SubViewport, time : float) -> void:
	if not is_instance_valid(frame) or not is_instance_valid(viewport):
		return
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return
	var rect := frame.get_global_rect()

	var shot := TextureRect.new()
	shot.texture = ImageTexture.create_from_image(image)
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_SCALE
	shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shot)
	shot.position = rect.position
	shot.size = rect.size

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(shot, "position", Vector2.ZERO, time)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(shot, "size", size, time)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tween.finished


## 交接给游戏本体。这里不用 change_scene_to_file：它先把旧场景删掉、下一帧才挂新场景，
## 中间会渲染出一帧什么都没有的画面（只剩默认清屏色，看起来像整屏发空）。
## 改成先把新场景挂进 root、把 current_scene 指过去，再丢掉标题——换场这一帧标题还在底下兜着。
func _swap_to_game() -> void:
	var packed := load(GAME_SCENE) as PackedScene
	if packed == null:
		push_error("TitleScreen：加载游戏场景失败 %s" % GAME_SCENE)
		return

	var game := packed.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	# 标题在这帧结束后才真正释放，所以换场的这一帧底下还有画面
	queue_free()


func _play_flash() -> void:
	var mat := flash.material as ShaderMaterial
	mat.set_shader_parameter("glow_color", COLOR_MINT)
	mat.set_shader_parameter("center", Vector2(0.69, 0.51))
	mat.set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))
	mat.set_shader_parameter("ring_radius", 0.0)
	mat.set_shader_parameter("ring_width", 0.045)
	mat.set_shader_parameter("core_strength", 0.25)
	mat.set_shader_parameter("intensity", 0.85)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_method(_set_flash_intensity, 0.85, 0.0, 0.45).set_ease(Tween.EASE_OUT)
	tween.tween_method(_set_flash_radius, 0.0, 1.15, 0.45).set_ease(Tween.EASE_OUT)


func _set_scan_progress(value : float) -> void:
	(scan.material as ShaderMaterial).set_shader_parameter("progress", value)


func _set_scan_intensity(value : float) -> void:
	(scan.material as ShaderMaterial).set_shader_parameter("intensity", value)


func _set_flash_intensity(value : float) -> void:
	(flash.material as ShaderMaterial).set_shader_parameter("intensity", value)


func _set_flash_radius(value : float) -> void:
	(flash.material as ShaderMaterial).set_shader_parameter("ring_radius", value)


func _on_close_input(event : InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			_quit()


func _quit() -> void:
	if _starting:
		return
	get_tree().quit()

#endregion


func _setup_highlighter() -> void:
	var highlighter := RulesHighlighter.new()
	highlighter.editor = code
	code.syntax_highlighter = highlighter
