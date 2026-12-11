class_name LevelSelect extends Control

## 关卡表所在脚本：只读它的 LEVELS / TITLES 常量，不实例化
const FLOW := preload("res://Scripts/LevelFlow.gd")

## 行在主题里的类型变体（Theme/onebit_ui_panels.tres 的 LevelRow）
const ROW_VARIATION := &"LevelRow"

signal level_picked(index: int)
signal closed()

## 每一行的高度（编号 + 关卡名）
const ROW_HEIGHT := 34.0

## 行里的文字颜色：选中那一行底色是奶油白，字要换成暗红才看得清
const COLOR_TEXT := Color(0.921569, 0.929412, 0.913725, 1.0)
const COLOR_TEXT_MUTED := Color(0.62, 0.65, 0.61, 1.0)
const COLOR_TEXT_SELECTED := Color(0.458824, 0.141176, 0.219608, 1.0)

## 悬停多久之后才真去加载关卡：鼠标顺着列表往下扫时不要连着读完 36 个场景。
## 第一次看某一关要现场解析 255KB（30ms 上下），停稳了再付这笔钱，扫过去就当没看见。
const PREVIEW_DELAY := 0.12
## 预览框住出生点和出口之后，两端各留多少余量（关卡像素）
const PREVIEW_PAD := 140.0
## 第一次显示预览时淡入的时长（之后再换关就用雪花盖住，不再淡入）
const PREVIEW_FADE := 0.12
## 换关的雪花：先盖满停一下，再散开露出新画面
const SNOW_HOLD := 0.05
const SNOW_CLEAR := 0.22

@onready var scroll : ScrollContainer = %Scroll
@onready var list : VBoxContainer = %List
@onready var hint : Label = %Hint
@onready var back : Button = %Back
@onready var preview_frame : SubViewportContainer = %PreviewFrame
@onready var preview_viewport : SubViewport = %PreviewViewport
@onready var preview_camera : Camera2D = %PreviewCamera
## 已经渲染过、现在直接贴图复用的那一层（和 PreviewFrame 互斥）
@onready var preview_shot : TextureRect = %PreviewShot
@onready var preview_question : Label = %PreviewQuestion
@onready var preview_snow : ColorRect = %PreviewSnow

var _buttons : Array[Button] = []
## 每一行里的两个标签：左边的编号、右边的关卡名（选中时一起换色）
var _num_labels : Array[Label] = []
var _name_labels : Array[Label] = []
var _levels : Array[String] = []
var _titles : Array[String] = []
## 当前选中的格子（0 起）
var _index : int = 0

## 鼠标正停在哪一格；-1 = 不在任何格子上（预览挂问号）
var _hover : int = -1
## 预览里正在显示的那一关；-1 = 没显示
var _preview_index : int = -1
## 预览里实例化出来的关卡
var _preview_level : Node = null
## 这一关的取景依据（出生点 + 出口的世界坐标），预览框尺寸变了要重新套一次
var _preview_anchors : Array[Vector2] = []
## 防抖令牌：每次请求 +1，延迟结束时对不上就说明鼠标已经移走了
var _preview_token : int = 0
## 雪花过渡的 tween（换得太快时先掐掉上一段）
var _snow_tween : Tween
## 已经读进内存的关卡场景（下标 → PackedScene）。
## load() 的结果只要没人引用，ResourceLoader 就会把它从缓存里丢掉，
## 所以反复悬停同一关时会一遍遍重新解析那 255KB（实测 16~38ms），这里自己留着。
var _scenes : Dictionary = {}
## 已经渲染好的预览画面（下标 → ImageTexture）。换回看过的关卡时直接贴图：
## 不用再实例化整关、也不用来回 free（那两笔加起来就是 50ms 上下的掉帧）。
## 一张 720×500 的贴图约 1.4MB，所以只留最近用到的几张。
var _shots : Dictionary = {}
## 最多留几张预览贴图
const SHOT_CACHE_LIMIT := 12


func _ready() -> void:
	visible = false
	_levels = FLOW.LEVELS.duplicate()
	_titles = FLOW.TITLES.duplicate()

	_build_rows()

	back.pressed.connect(close)
	back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# 预览框平时不重画：镜头是死的、预览里也没有玩家在动，画面本来就是一张静止的图。
	# 每帧重画等于每帧把整关（两层约 1.6 万格背景 + 全部图块）再画一遍，纯属白烧；
	# 只在换关 / 视口尺寸变了时用 _request_preview_frame() 要一帧。
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	# 预览框被拉伸（窗口缩放、面板重新排版）时按新的长宽比重新取景
	preview_viewport.size_changed.connect(_reframe_preview)
	# CRT 的像素尺度和子视口对齐（色差、摩尔纹间距、圆角都按它算）
	_push_crt_source_size()

	_refresh()
	_apply_preview(-1)


## 打开面板：默认落在存档那一关上（没有存档就从第 1 关开始）
## 提示音由调用方（主菜单的确认）负责，这里不重复响
func open(from_index : int = -1) -> void:
	if visible:
		return
	visible = true
	var last := maxi(_buttons.size() - 1, 0)
	_index = clampi(from_index, 0, last) if from_index >= 0 else clampi(_index, 0, last)
	_refresh()
	# 刚打开时鼠标还不在任何格子上，先把问号挂回去
	_hover = -1
	_apply_preview(-1)


func close() -> void:
	if not visible:
		return
	visible = false
	_hover = -1
	_preview_token += 1
	_hide_snow()
	_apply_preview(-1)
	AudioManager.play(AudioManager.Sound.UiCancel, -10.0)
	closed.emit()


## 键盘 / 手柄：方向键在格子里走，Enter 确认，Esc 收起。
## 返回 true 表示这条输入被吃掉了，调用方不用再处理。
func handle_input(event : InputEvent) -> bool:
	if not visible or not (event is InputEventKey):
		return false
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return false

	if key.is_action_pressed("ui_cancel") or key.physical_keycode == KEY_ESCAPE:
		close()
		return true
	if key.is_action_pressed("ui_accept") or key.physical_keycode == KEY_ENTER or key.physical_keycode == KEY_SPACE:
		_pick(_index)
		return true

	# 方向用物理键码兜底：手搓的 InputEventKey（测试 / 某些手柄映射）可能只填了 physical_keycode
	var left := key.is_action_pressed("ui_left") or key.physical_keycode == KEY_A or key.physical_keycode == KEY_LEFT
	var right := key.is_action_pressed("ui_right") or key.physical_keycode == KEY_D or key.physical_keycode == KEY_RIGHT
	var up := key.is_action_pressed("ui_up") or key.physical_keycode == KEY_W or key.physical_keycode == KEY_UP
	var down := key.is_action_pressed("ui_down") or key.physical_keycode == KEY_S or key.physical_keycode == KEY_DOWN

	# 只有一列，上下左右都是「上一条 / 下一条」；左右也接上，免得按键像坏了
	if left:
		_move(-1)
		return true
	if right:
		_move(1)
		return true
	if up:
		_move(-1)
		return true
	if down:
		_move(1)
		return true
	return false


## 上下走一条；走到头就停住，不绕回另一端（列表很长，绕圈容易点错）
func _move(delta : int) -> void:
	if _buttons.is_empty():
		return
	var target := _index + delta
	if target < 0 or target >= _buttons.size():
		return
	_index = target
	AudioManager.play(AudioManager.Sound.UiHover, -12.0)
	_refresh()


func _pick(index : int) -> void:
	if index < 0 or index >= _levels.size():
		return
	_index = index
	visible = false
	AudioManager.play(AudioManager.Sound.UiConfirm, -4.0)
	level_picked.emit(index)


#region 搭列表

## 一关一行：左边编号、右边关卡名，外观走主题的 LevelRow 变体。
## 文字用两个 Label 而不是 Button 自己的 text —— 编号要单独压暗、并且靠右对齐成一列。
func _build_rows() -> void:
	for button in _buttons:
		# 先摘出容器再释放，免得这一帧里新旧行一起参与排版
		list.remove_child(button)
		button.queue_free()
	_buttons.clear()
	_num_labels.clear()
	_name_labels.clear()

	for i in _levels.size():
		var row := Button.new()
		row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
		row.focus_mode = Control.FOCUS_NONE
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.theme_type_variation = ROW_VARIATION
		# toggle + pressed 状态 = 「这一条是当前选中的」，样式由主题的按下贴图给出
		row.toggle_mode = true
		row.mouse_entered.connect(_on_cell_hover.bind(i))
		row.mouse_exited.connect(_on_cell_exit.bind(i))
		row.pressed.connect(_pick.bind(i))
		list.add_child(row)

		# 行内布局：Button 不是容器，子节点自己按整块铺开
		var margin := MarginContainer.new()
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		margin.add_theme_constant_override("margin_left", 10)
		margin.add_theme_constant_override("margin_right", 10)
		row.add_child(margin)

		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_theme_constant_override("separation", 12)
		margin.add_child(line)

		var num := Label.new()
		num.custom_minimum_size = Vector2(28, 0)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num.add_theme_font_size_override("font_size", 20)
		num.text = "%02d" % (i + 1)
		line.add_child(num)

		var title := Label.new()
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.clip_text = true
		title.add_theme_font_size_override("font_size", 20)
		title.text = _titles[i] if i < _titles.size() else "未命名"
		line.add_child(title)

		_buttons.append(row)
		_num_labels.append(num)
		_name_labels.append(title)

#endregion


func _on_cell_hover(index : int) -> void:
	if not visible:
		return
	_hover = index
	_request_preview(index)
	if index == _index:
		return
	_index = index
	AudioManager.play(AudioManager.Sound.UiHover, -14.0)
	_refresh()


## 鼠标离开某一格：只有它还停在这一格上时才挂回问号。
## （移到相邻格子时，新的 mouse_entered 可能先到，这时 _hover 已经不是它了）
func _on_cell_exit(index : int) -> void:
	if _hover != index:
		return
	_hover = -1
	_request_preview(-1)


## 点亮选中那一条：底色由主题的 pressed 贴图给出，行里的字自己换色
## （选中行是奶油白底，还留浅色字就看不清了）
func _refresh() -> void:
	for i in _buttons.size():
		var selected := i == _index
		_buttons[i].set_pressed_no_signal(selected)
		_name_labels[i].add_theme_color_override("font_color",
				COLOR_TEXT_SELECTED if selected else COLOR_TEXT)
		_num_labels[i].add_theme_color_override("font_color",
				COLOR_TEXT_SELECTED if selected else COLOR_TEXT_MUTED)

	hint.text = _hint_text()
	# 键盘走到看不见的地方时跟着滚：布局还没算完，等这一帧结束再滚
	_ensure_index_visible.call_deferred()


## 把选中的那一行滚进可视范围（已经看得见就不动）
func _ensure_index_visible() -> void:
	if not is_inside_tree() or _index < 0 or _index >= _buttons.size():
		return
	scroll.ensure_control_visible(_buttons[_index])


func _hint_text() -> String:
	if _levels.is_empty():
		return ""
	var level_title := _titles[_index] if _index >= 0 and _index < _titles.size() else "未命名"
	return "第 %d / %d 关   %s" % [_index + 1, _levels.size(), level_title]


#region 预览面板

## 请求显示第几关的预览；-1 表示挂回问号。
## 中间压一小段延迟：鼠标顺着列表往下扫时，只有停下来的那条才会真去读场景。
func _request_preview(index : int) -> void:
	_preview_token += 1
	var token := _preview_token

	if index < 0:
		_apply_preview(-1)
		return
	if index == _preview_index:
		return

	await get_tree().create_timer(PREVIEW_DELAY).timeout
	# 等待期间鼠标又移走了（或者面板已经被选关关掉了）：这次的请求作废
	if not is_instance_valid(self) or token != _preview_token or not visible or _hover != index:
		return
	_apply_preview(index)


## 真正换掉预览里的关卡。index 为 -1 时清空并挂回问号
func _apply_preview(index : int) -> void:
	# 已经在显示这一关就不用重来（重来会重新读场景、重新取景，白费一次加载）
	if index >= 0 and index == _preview_index and (is_instance_valid(_preview_level) or preview_shot.visible):
		return

	# 换之前画面里有没有东西：有就走雪花，第一次（问号 → 关卡）才用淡入。
	# 雪花还在散的时候又换，也按「有画面」处理，等于接着换一次台
	var replaced := (_preview_index >= 0 and is_instance_valid(_preview_level)) or preview_snow.visible

	if index < 0 or index >= _levels.size():
		_clear_preview()
		_preview_index = -1
		_preview_anchors.clear()
		_show_question(true)
		if replaced and visible:
			_play_snow()
		return

	# 这一关之前渲染过：直接贴那张图，不实例化、也不重画
	var shot := _shots.get(index) as Texture2D
	if shot != null:
		_clear_preview()
		_preview_index = index
		_preview_anchors.clear()
		_show_shot(shot)
		if replaced and visible:
			_play_snow()
		else:
			_fade_in_preview()
		return

	# 这一关的场景还没在内存里：sync 读一次，然后自己留着（见 _scenes 的注释）。
	# 读完就一直在，来回悬停只有第一次要付这 30ms 上下的解析钱
	var packed := _scenes.get(index) as PackedScene
	if packed == null:
		packed = load(_levels[index]) as PackedScene
		if packed == null:
			push_warning("LevelSelect：加载关卡失败 %s" % _levels[index])
			_preview_index = -1
			_preview_anchors.clear()
			_show_question(true)
			return
		_scenes[index] = packed

	_clear_preview()
	_preview_index = index

	var level := packed.instantiate()
	# 出生点一进树就会生成玩家（带相机、带输入、带状态机），预览里只要静态画面，先摘掉
	_preview_anchors = _prepare_preview(level)
	# 预览里只是一张静止的截图：关卡自己的脚本和动画（出口精灵、开关门、移动平台、
	# 背景滚动纹样…）一帧都不用跑。加进树之前就关掉处理，整棵子树会继承这个设置
	level.process_mode = Node.PROCESS_MODE_DISABLED
	preview_viewport.add_child(level)
	_preview_level = level

	_frame_preview()
	_show_question(false)
	_request_preview_frame()
	# 这一帧画完就把画面抓下来存着，下次再到这一关就直接贴图
	_cache_preview_shot(index)

	# 换台：雪花先盖住这一帧，新关卡在下面悄悄换好，雪花散开时就完成了切换
	if replaced and visible:
		_play_snow()
	else:
		_fade_in_preview()


## 等预览画完，把画面抓成贴图缓存起来。
## get_image() 是一次 GPU→CPU 回读，几毫秒，每关只付一次。
func _cache_preview_shot(index : int) -> void:
	await RenderingServer.frame_post_draw
	# 等这一帧的工夫里可能已经换关了 / 面板关掉了，那就别抓（会存成别人的画面）
	if not is_instance_valid(self) or _preview_index != index or not is_instance_valid(_preview_level):
		return
	var image := preview_viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return
	_shots[index] = ImageTexture.create_from_image(image)
	# 只留最近用到的几张，按插入顺序丢最老的
	while _shots.size() > SHOT_CACHE_LIMIT:
		_shots.erase(_shots.keys()[0])


func _clear_preview() -> void:
	if is_instance_valid(_preview_level):
		# 立刻 free：queue_free 会让上一关在下一帧里还画一遍
		if _preview_level.get_parent() != null:
			_preview_level.get_parent().remove_child(_preview_level)
		_preview_level.free()
	_preview_level = null


## 问号 / 实时画面 / 缓存的贴图三者互斥。
## 问号现在也画在预览子视口里（挂在 QuestionLayer 上，不吃相机缩放），
## 这样它和关卡走同一张贴图、同一套 CRT；所以「没有关卡」时不是把画面藏掉，
## 而是让视口显示一张「暗底 + 问号」的屏幕。
func _show_question(on : bool) -> void:
	preview_question.visible = on
	preview_frame.visible = true
	preview_shot.visible = false
	preview_frame.modulate.a = 1.0
	preview_shot.modulate.a = 1.0
	# 视口平时只在内容变化时画一帧；切到问号 / 切回关卡都要请它重画，
	# 否则屏幕里还留着上一关的画面
	_request_preview_frame()


## 贴一张之前渲染好的预览图（不实例化关卡，也不重画）
func _show_shot(shot : Texture2D) -> void:
	preview_shot.texture = shot
	preview_shot.modulate.a = 1.0
	preview_shot.visible = true
	preview_frame.visible = false
	preview_question.visible = false


func _fade_in_preview() -> void:
	preview_frame.modulate.a = 0.0
	preview_shot.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(preview_frame, "modulate:a", 1.0, PREVIEW_FADE)
	tween.parallel().tween_property(preview_shot, "modulate:a", 1.0, PREVIEW_FADE)


## 换台雪花：立刻盖满 → 停一小会（这段时间画面已经换好） → 散开露出新关卡。
## 雪花是压在预览框上的一层 ColorRect，所以下面的关卡要直接显示出来，不能再淡入
func _play_snow() -> void:
	# 雪花和问号同时存在时，雪花盖在最上面，这里只负责让它可见
	preview_frame.modulate.a = 1.0
	preview_shot.modulate.a = 1.0

	if _snow_tween != null and _snow_tween.is_valid():
		_snow_tween.kill()
	preview_snow.visible = true
	preview_snow.modulate.a = 1.0
	# 换台那一下的唱针声；音高抖一点，连续换关不会像同一段在复读
	AudioManager.play(AudioManager.Sound.SnowSwitch, -16.0, randf_range(0.9, 1.12))

	_snow_tween = create_tween()
	_snow_tween.tween_interval(SNOW_HOLD)
	_snow_tween.tween_property(preview_snow, "modulate:a", 0.0, SNOW_CLEAR)\
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_snow_tween.tween_callback(_hide_snow)


func _hide_snow() -> void:
	if _snow_tween != null and _snow_tween.is_valid():
		_snow_tween.kill()
	preview_snow.visible = false


## 扫一遍关卡，把它改成适合当缩略图的样子：
##   1. 收下出生点和出口的坐标当取景依据，然后把出生点节点摘掉（它一进树就生成玩家）；
##   2. 把视差钉住 —— Parallax2D 是按镜头偏移摆的，预览镜头停在关卡正中不动，
##      让它跟着算只会把背景推到一个和游戏里不同的位置，钉住后背景就待在作者摆的地方。
## 返回用于取景的坐标表；两样都没有时返回空表（预览就退回原点）
func _prepare_preview(level : Node) -> Array[Vector2]:
	var anchors : Array[Vector2] = []
	var spawners : Array[Node] = []
	_collect_anchors(level, anchors, spawners)

	for spawner in spawners:
		var parent := spawner.get_parent()
		if parent != null:
			parent.remove_child(spawner)
		spawner.free()
	return anchors


func _collect_anchors(node : Node, anchors : Array[Vector2], spawners : Array[Node]) -> void:
	if node is PlayerSpawner:
		spawners.append(node)
		anchors.append((node as Node2D).global_position)
	elif node is Exit:
		anchors.append((node as Node2D).global_position)
	elif node is Parallax2D:
		(node as Parallax2D).scroll_scale = Vector2.ZERO
	for child in node.get_children():
		_collect_anchors(child, anchors, spawners)


## 摄像机的取景：把出生点和所有出口都装进去，两端各留一圈。
## 关卡根节点都摆在世界原点，所以摘下来时读到的坐标可以直接当世界坐标用。
func _frame_preview() -> void:
	var view := Vector2(preview_viewport.size)
	if _preview_anchors.is_empty():
		preview_camera.position = Vector2.ZERO
		preview_camera.zoom = Vector2.ONE
		preview_camera.make_current()
		return

	var lo := _preview_anchors[0]
	var hi := _preview_anchors[0]
	for point in _preview_anchors:
		lo.x = minf(lo.x, point.x)
		lo.y = minf(lo.y, point.y)
		hi.x = maxf(hi.x, point.x)
		hi.y = maxf(hi.y, point.y)

	lo -= Vector2(PREVIEW_PAD, PREVIEW_PAD)
	hi += Vector2(PREVIEW_PAD, PREVIEW_PAD)

	var span := hi - lo
	span.x = maxf(span.x, 1.0)
	span.y = maxf(span.y, 1.0)

	var zoom := minf(view.x / span.x, view.y / span.y)
	preview_camera.position = (lo + hi) * 0.5
	preview_camera.zoom = Vector2(zoom, zoom)
	preview_camera.make_current()


func _reframe_preview() -> void:
	# 预览框尺寸变了：之前抓的贴图是旧长宽比，全部作废，下次悬停重新渲染
	_shots.clear()
	_push_crt_source_size()
	if _preview_index >= 0 and is_instance_valid(_preview_level):
		_frame_preview()
		# 长宽比变了，之前那张画面作废，按新取景再画一帧
		_request_preview_frame()


## CRT 着色器按 source_size 算像素（色差偏移、摩尔纹间距、圆角半径），
## 子视口被 SubViewportContainer 拉伸时会变，所以要跟着推。
## 实时画面（PreviewFrame）和缓存的贴图（PreviewShot）共用同一个材质，推一次就够。
func _push_crt_source_size() -> void:
	var material := preview_frame.material as ShaderMaterial
	if material == null:
		return
	material.set_shader_parameter("source_size", Vector2(preview_viewport.size))


## 请预览视口重画一帧，画完就回到「不重画」的状态。
## 先把模式落回 DISABLED 再拨到 ONCE：万一当前已经是 ONCE，直接再写一次不一定能重新触发。
func _request_preview_frame() -> void:
	if not is_instance_valid(preview_viewport):
		return
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

#endregion
