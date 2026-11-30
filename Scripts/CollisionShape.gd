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

## 上一帧的顶点，用来发现 polygon 被改了（原生属性没有 changed 信号）
var _last_polygon : PackedVector2Array = PackedVector2Array()
var _last_build_mode : int = CollisionPolygon2D.BUILD_SOLIDS

func _ready() -> void:
	_last_polygon = polygon
	_last_build_mode = build_mode
	queue_redraw()

func _process(_delta : float) -> void:
	# 顶点数和数量都很少，每帧比对一次的开销可以忽略，换来改点就立刻重画
	if polygon != _last_polygon or build_mode != _last_build_mode:
		_last_polygon = polygon
		_last_build_mode = build_mode
		queue_redraw()

func _draw() -> void:
	if polygon.size() < 3:
		return
	
	# SOLIDS 填内部；SEGMENTS 只是几条边，填了反而是错的
	if build_mode == CollisionPolygon2D.BUILD_SOLIDS and fill_color.a > 0.0:
		draw_colored_polygon(polygon, fill_color)
	
	# 描边要闭合，所以末尾补回首点
	var closed := polygon.duplicate()
	closed.append(polygon[0])
	draw_polyline(closed, outline_color, outline_width, true)
