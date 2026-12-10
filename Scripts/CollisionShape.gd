class_name CollisionShape
extends CollisionPolygon2D

## 形状内部填充色（只在 SOLIDS 模式下生效）。
@export var fill_color : Color = Color(0.36, 0.85, 0.5, 0.9)
## 边缘描边色。
@export var outline_color : Color = Color(0.16, 0.45, 0.26, 1.0)
## 描边宽度，单位像素。
@export var outline_width : float = 2.0

## 规则语言能不能改这个碰撞体。
## 侧边栏只会列出勾上的碰撞体，代码里也只能写这些；出口默认不勾，改不了。
@export var modiferable : bool = false

## 碰撞体是否生效。规则语言里写 <物件>.collision.enabled = true / false，
## 实际落在 CollisionPolygon2D.disabled 上（取反）：关掉后物体还在画面上，只是碰撞消失。
## 也导出到检查器，方便关卡作者一摆出来就关掉某块碰撞。
## 想在物理回调（body_entered 之类）里改，用 set_enabled_deferred()。
@export var enabled : bool = true:
	get:
		return not disabled
	set(value):
		disabled = not value

## 上一帧的顶点，用来发现 polygon 被改了（原生属性没有 changed 信号）
var _last_polygon : PackedVector2Array = PackedVector2Array()
var _last_build_mode : int = CollisionPolygon2D.BUILD_SOLIDS
## 上一帧的探针亮度，变了才重画
var _last_strength : float = 0.0

func _ready() -> void:
	_last_polygon = polygon
	_last_build_mode = build_mode
	EventBus.collision_display_changed.connect(_on_collision_display_changed)
	# IDE 里选中 / 取消选中这个碰撞体时也要重画，不等探针
	EventBus.inspect_target_changed.connect(_on_inspect_target_changed)
	queue_redraw()

func _process(_delta : float) -> void:
	# 顶点数和数量都很少，每帧比对一次的开销可以忽略，换来改点就立刻重画
	if polygon != _last_polygon or build_mode != _last_build_mode:
		_last_polygon = polygon
		_last_build_mode = build_mode
		queue_redraw()
	# 探针亮度的包络每帧都在变，跟着重画 —— 这就是「闪一下再逐渐熄灭」的来源
	if EventBus.collision_display_visible and not is_equal_approx(EventBus.peek_strength, _last_strength):
		_last_strength = EventBus.peek_strength
		queue_redraw()

## 探针亮 / 灭时只清掉绘制，物理照旧
func _on_collision_display_changed(_visible : bool) -> void:
	queue_redraw()

## IDE 里换了选中的碰撞体：自己是不是被选中的那一份可能变了
func _on_inspect_target_changed(_target : Node) -> void:
	queue_redraw()

## 在物理回调（body_entered 之类）里改 enabled 时用这个：
## CollisionPolygon2D.disabled 不能在同一次物理步里直接写，要延迟到物理帧外。
func set_enabled_deferred(value : bool) -> void:
	set_deferred("disabled", not value)


func _draw() -> void:
	# 没亮也不在选中状态就什么都不画，碰撞本身不受影响
	if polygon.size() < 3 or not EventBus.is_collision_shown(self):
		return

	# 亮度：探针亮着时走 EventBus 的包络（一起手过曝、再逐渐熄灭）；
	# IDE 里选中的那个不跟着闪，恒亮
	var strength := 1.0
	if EventBus.collision_display_visible:
		strength = EventBus.peek_strength
	if strength <= 0.001:
		return

	# 过曝那一下往白里推一点，读起来像「闪了一下」而不是单纯变得更不透明
	var over := clampf(strength - 1.0, 0.0, 1.0)
	var fill := _tinted(fill_color, strength, over)
	var outline := _tinted(outline_color, strength, over)

	# SOLIDS 填内部；SEGMENTS 只是几条边，填了反而是错的
	if build_mode == CollisionPolygon2D.BUILD_SOLIDS and fill.a > 0.0:
		draw_colored_polygon(polygon, fill)

	# 描边要闭合，所以末尾补回首点
	var closed := polygon.duplicate()
	closed.append(polygon[0])
	draw_polyline(closed, outline, outline_width, true)


## 按亮度包络调一个颜色：透明度跟 strength 走，strength>1 时往奶白提一点
func _tinted(base : Color, strength : float, over : float) -> Color:
	var c := base
	c.a = clampf(base.a * strength, 0.0, 1.0)
	if over > 0.0:
		c = c.lerp(Color(1.0, 1.0, 1.0, c.a), over * 0.55)
	return c
