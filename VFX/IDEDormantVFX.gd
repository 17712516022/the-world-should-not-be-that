class_name IDEDormantVFX extends Control

## IDE 没被激活时盖在它上面的一层：整块压暗，中间三个大方块像省略号一样做波浪起伏。
##
## 「激活」看的是 GUI 焦点在不在 IDE 里面：写代码（CodeEdit 有焦点）、在侧栏搜索框
## 里打字都算激活；焦点交还给子视口之后（比如「编译」通过后交棒、或者点了「退出」）
## 才盖上这一层，一眼就能看出现在按键是给角色的。
##
## 焦点回到 IDE 时不让罩子直接淡掉，而是让省略号自己收场：波浪先停，三点从左到右
## 依次亮满，再压成一条横线并向中间合并，最后横线向右擦掉，罩子在同一段里淡出。
## 中途焦点又跑回子视口就倒放这段，点重新浮起来，不会跳一变。
##
## 编译结果（绿勾 / 红叉）还在屏幕上时不盖：那一下刚 release_focus，焦点已经走了，
## 罩子要是立刻压上去就把勾盖掉了。等结果完全淡出、再空一小段（HOLD_AFTER_RESULT）
## 才起，读起来是「勾收干净了，然后轮到三个点」。
##
## 只画不吃鼠标（MOUSE_FILTER_IGNORE）：点在层上照样落到下面的代码区，
## 点进代码区拿到焦点，这层就自己收掉，不需要额外做「点击消失」。
##
## 由 IDE 根节点（Scripts/IDE/IDEWindow.gd）在 _ready 里 spawn 成最后一个子节点，
## 所以压在窗框上面。IDE 收起、或者正在播 CRT 收放动画时都不显示：
## 那两个状态下不该再提示「未激活」。

## CompileVFX 所在的组（VFX/CompileVFX.gd 自己加进去）
const COMPILE_VFX_GROUP := "compile_vfx"

## 压暗整块 IDE 的罩子；留一点透明度，让底下的窗框还看得见轮廓
const VEIL := Color(0.019608, 0.023529, 0.039216, 0.82)
## 方块的颜色：奶油白，和编辑器里的文字同一档
const BLOCK_COLOR := Color(0.921569, 0.929412, 0.913725, 1.0)

## 波浪：相位速度（弧度 / 秒）、三个方块之间错开的相位、起伏高度占半边长的比例
const WAVE_SPEED := 3.4
const PHASE_GAP := 0.85
const WAVE_RATIO := 0.85
## 波谷里的方块压到多暗（波峰是 1.0）
const BLOCK_DIM := 0.62

## 方块半边长按 IDE 短边算，再卡在这个区间里；方块间距 = 半边长 × 这个倍数
const BLOCK_HALF_RATIO := 0.058
const BLOCK_HALF_MIN := 14.0
const BLOCK_HALF_MAX := 30.0
const BLOCK_GAP_RATIO := 3.1

## 淡入时长（失活时罩子现出来），以及编译结果收干净之后还要空多久才起（秒）
const FADE_TIME := 0.16
const HOLD_AFTER_RESULT := 0.14

## 开局先空几帧再定状态：CodeEdit 是延迟取焦的，第一帧还没拿到焦点，
## 照那一下判断会在开场白播一次收笔
const STARTUP_FRAMES := 3

## 激活收笔：整段时长，以及各拍在时间轴上的位置（秒，都从激活那一刻算起）
const EXIT_TIME := 0.5
## 停波：振幅按 EASE_OUT 收到 0，三点从波浪里落回中线
const EXIT_STOP_END := 0.1
## 点完：三点从左到右依次亮满，每点亮 EXIT_LIGHT_TIME、错开 EXIT_LIGHT_STEP
const EXIT_LIGHT_START := 0.1
const EXIT_LIGHT_STEP := 0.05
const EXIT_LIGHT_TIME := 0.05
## 压线：方块压成横条，同时横向长到和邻居接上
const EXIT_SQUASH_START := 0.25
const EXIT_SQUASH_END := 0.34
## 擦掉：可见的左边界从左端往右走，走到右端就整条不见
const EXIT_WIPE_END := 0.42
## 罩子比横线晚一点开始淡出，横线擦完时罩子还剩一点暗，奶白色的线不会浮在亮底上
const EXIT_VEIL_START := 0.3
const EXIT_VEIL_TIME := EXIT_TIME - EXIT_VEIL_START
## 压成横线后的高度；整像素，免得糊成灰边
const LINE_HEIGHT := 3.0
## 激活途中焦点又跑回来时，收笔倒放的时长
const EXIT_REVERSE_TIME := 0.12

var _time: float = 0.0
var _alpha: float = 0.0
## 激活收笔的进度：0 = 省略号还在摆，1 = 收干净
var _exit_t: float = 0.0
## 开局等取焦的帧数
var _frames: int = 0
## 编译结果刚收完还要等的秒数
var _rest: float = 0.0


## 挂到 IDE 根节点上；已经有了就返回原来那层
static func spawn(host: Control) -> IDEDormantVFX:
	if host == null:
		return null
	var existing := host.get_node_or_null("IDEDormantVFX") as IDEDormantVFX
	if existing != null:
		return existing

	var fx := IDEDormantVFX.new()
	fx.name = "IDEDormantVFX"
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.visible = false
	host.add_child(fx)
	fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return fx


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _is_result_playing():
		# 勾 / 叉还在（含淡出）：一直重置计时，等它彻底收掉才允许起
		_rest = HOLD_AFTER_RESULT
	elif _rest > 0.0:
		_rest = maxf(_rest - delta, 0.0)

	var dormant := _rest <= 0.0 and _is_dormant()

	if _frames < STARTUP_FRAMES:
		_frames += 1
		# 等够帧数再直接落到该有的状态，不播收笔
		if _frames == STARTUP_FRAMES:
			_alpha = 1.0 if dormant else 0.0
			_exit_t = 0.0
			visible = _alpha > 0.001
		return

	if dormant:
		# 失活：罩子照旧淡入；收笔要是没放完就倒放，点重新浮起来
		_alpha = move_toward(_alpha, 1.0, delta / FADE_TIME)
		if _exit_t > 0.0:
			_exit_t = move_toward(_exit_t, 0.0, delta / EXIT_REVERSE_TIME)
	else:
		if _alpha > 0.0:
			# 激活：省略号收笔，收干净了才把罩子摘掉
			_exit_t = move_toward(_exit_t, 1.0, delta / EXIT_TIME)
			if _exit_t >= 1.0:
				_alpha = 0.0
				_exit_t = 0.0
		else:
			_exit_t = 0.0

	# 淡到看不见就停手：不再占一帧的 queue_redraw
	visible = _alpha > 0.001
	if not visible:
		return
	# 收笔一开始波就冻住，振幅交给 _exit_t 收，点不会在滑动中丢掉形状
	if _exit_t <= 0.0:
		_time += delta
	queue_redraw()


## 编译结果（绿勾 / 红叉）还在屏幕上
func _is_result_playing() -> bool:
	for node in get_tree().get_nodes_in_group(COMPILE_VFX_GROUP):
		var fx := node as CompileVFX
		if fx != null and fx.is_showing_result():
			return true
	return false


## IDE 在屏幕上、没在播收放动画，而且焦点不在 IDE 里面（= 按键正给角色）
func _is_dormant() -> bool:
	var ide := get_parent() as Control
	if ide == null or not ide.is_visible_in_tree():
		return false
	if ide.has_method("is_animating") and ide.is_animating():
		return false

	var focused := get_viewport().gui_get_focus_owner()
	return focused == null or not ide.is_ancestor_of(focused)


func _draw() -> void:
	if size.x < 1.0:
		return

	# 收笔时间轴（秒）：0 → EXIT_TIME。罩子和点共用这条淡出
	var t := _exit_t * EXIT_TIME
	var fade := 1.0 - clampf((t - EXIT_VEIL_START) / EXIT_VEIL_TIME, 0.0, 1.0)
	var shown := clampf(_alpha * fade, 0.0, 1.0)
	if shown <= 0.0:
		return

	draw_rect(Rect2(Vector2.ZERO, size), Color(VEIL.r, VEIL.g, VEIL.b, VEIL.a * shown), true)

	var half := clampf(minf(size.x, size.y) * BLOCK_HALF_RATIO, BLOCK_HALF_MIN, BLOCK_HALF_MAX)
	var gap := half * BLOCK_GAP_RATIO
	var center := size * 0.5

	# 停波：振幅按 EASE_OUT 收到 0，三点从波浪里落回中线
	var stop := clampf(t / EXIT_STOP_END, 0.0, 1.0)
	var amp := (1.0 - stop) * (1.0 - stop)
	# 压线：方块纵向压薄、横向长到和邻居接上，最后连成一条
	var squash := clampf((t - EXIT_SQUASH_START) / (EXIT_SQUASH_END - EXIT_SQUASH_START), 0.0, 1.0)
	var dot_half := lerpf(half, gap * 0.5, squash)
	var dot_half_h := lerpf(half, LINE_HEIGHT * 0.5, squash)
	# 擦掉：可见的左边界从左端往右走，走到右端就整条不见
	var wipe := clampf((t - EXIT_SQUASH_END) / (EXIT_WIPE_END - EXIT_SQUASH_END), 0.0, 1.0)
	var wipe_left := lerpf(center.x - (gap + dot_half), center.x + (gap + dot_half), wipe)

	# 先把三块的框和色都算好：描边统一先画，填充后画，
	# 合并时邻居的描边不会压在中间那块的填充上，接缝才没有暗线
	var boxes: Array[Rect2] = []
	var tints: Array[Color] = []
	for i in 3:
		# 三个方块错开相位，同一条正弦从头跑到尾，看起来就是一道横着走的波
		var lift := sin(_time * WAVE_SPEED - float(i) * PHASE_GAP) * amp
		# 依次亮满：每点晚 EXIT_LIGHT_STEP 起，用自己的窗口把亮度抬到全亮
		var lit := clampf((t - (EXIT_LIGHT_START + float(i) * EXIT_LIGHT_STEP)) / EXIT_LIGHT_TIME, 0.0, 1.0)
		var middle := Vector2(
				center.x + (float(i) - 1.0) * gap,
				center.y - lift * half * WAVE_RATIO)
		# 落在整像素上：方块边缘斜着压在半个像素之间会糊成灰边
		var left := roundf(middle.x - dot_half)
		var right := roundf(middle.x + dot_half)
		if wipe > 0.0:
			left = maxf(left, roundf(wipe_left))
		if right - left < 1.0:
			continue
		boxes.append(Rect2(
				Vector2(left, roundf(middle.y - dot_half_h)),
				Vector2(right - left, roundf(dot_half_h * 2.0))))
		var bright := lerpf(lerpf(BLOCK_DIM, 1.0, (lift + 1.0) * 0.5), 1.0, lit)
		tints.append(Color(BLOCK_COLOR.r, BLOCK_COLOR.g, BLOCK_COLOR.b,
				BLOCK_COLOR.a * shown * bright))

	for box in boxes:
		# 先垫一圈近黑的边，深色罩子上边缘才不糊
		draw_rect(box.grow(2.0), Color(0.02, 0.02, 0.03, shown), true)
	for i in boxes.size():
		draw_rect(boxes[i], tints[i], true)
