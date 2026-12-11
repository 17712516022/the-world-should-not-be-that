extends Control

## 标题右边的叠层：这一屏的“渲染层”和“碰撞层”都画在这里。
## 奶油白的大字是渲染，暗红残影 + 绿色框是碰撞，两者差 (+8, -6)，
## 和左边代码区的 Title.collision.position_* 两行对应。
## 点“开始游戏”时 align_collision() 把错位收成 0，再交接给关卡。

const FONT_UI : Font = preload("res://Theme/font_ui.tres")
const FONT_CODE : Font = preload("res://Theme/font_code.tres")

const TITLE := "这个世界不应该是这样的"
const SUBTITLE := "render != collision"
const PREVIEW_TAG := "PREVIEW 01"
const BUILD_TAG := "build 0.1  /  remote session"

const TITLE_SIZE := 64
const TITLE_Y := 260.0
const SUBTITLE_SIZE := 32
const TAG_SIZE := 32
const PREVIEW_SIZE := 20
const BUILD_SIZE := 32

const COLOR_CREAM := Color(0.921569, 0.929412, 0.913725, 1.0)
const COLOR_RED := Color(0.858824, 0.241176, 0.319608, 1.0)
const COLOR_GREEN := Color(0.478431, 0.831373, 0.494118, 1.0)
const COLOR_MUTED := Color(0.470588, 0.529412, 0.486275, 1.0)
const COLOR_BACK := Color(0.019608, 0.023529, 0.039216, 1.0)

## 绿框和文字之间的留白
const PAD := 8.0

## 代码里写死的碰撞偏移；绿框和残影就按这个量错开
var _base_offset := Vector2(28.0, -16.0)
## 当前显示用的偏移：一开始故意放得很远，走进来之后缓到 _base_offset
var _offset := Vector2(38.0, -26.0)
var _aligning := false
var _time := 0.0
var _blink := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 开始游戏时把碰撞层扶正：偏移收到 0，标签改成 collision 0, 0
func align_collision() -> void:
	_aligning = true
	_base_offset = Vector2.ZERO


func _process(delta : float) -> void:
	_time += delta
	_blink += delta

	var target := _base_offset
	if not _aligning:
		target += Vector2(sin(_time * 0.9), cos(_time * 0.7)) * 1.4
	_offset = _offset.lerp(target, 1.0 - exp(-5.0 * delta))
	queue_redraw()


func _draw() -> void:
	_draw_preview_tag()
	_draw_title()
	_draw_build_tag()


func _draw_title() -> void:
	var text_size := FONT_UI.get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE)
	var ascent := FONT_UI.get_ascent(TITLE_SIZE)
	var x := roundf((size.x - text_size.x) * 0.5)
	var baseline := roundf(TITLE_Y + ascent)
	var off := Vector2(roundf(_offset.x), roundf(_offset.y))

	# 碰撞层的残影：和绿框一起偏移，压在奶油白字的后面
	draw_string(FONT_UI, Vector2(x, baseline) + off, TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, Color(COLOR_RED, 0.55))
	# 渲染层
	draw_string(FONT_UI, Vector2(x, baseline), TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, TITLE_SIZE, COLOR_CREAM)

	var box := Rect2(Vector2(x, TITLE_Y) + off - Vector2(PAD, PAD), text_size + Vector2(PAD * 2.0, PAD * 2.0))
	_draw_collider(box)

	# 副标题：一个永远成立的“规则”
	var sub_size := FONT_CODE.get_string_size(SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, SUBTITLE_SIZE)
	var sub_x := roundf((size.x - sub_size.x) * 0.5)
	var sub_baseline := roundf(TITLE_Y + text_size.y + 20.0 + FONT_CODE.get_ascent(SUBTITLE_SIZE))
	draw_string(FONT_CODE, Vector2(sub_x, sub_baseline), SUBTITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, SUBTITLE_SIZE, COLOR_MUTED)
	if fmod(_blink, 1.0) < 0.6:
		draw_rect(Rect2(Vector2(sub_x + sub_size.x + 6.0, sub_baseline - SUBTITLE_SIZE + 2.0), Vector2(8.0, SUBTITLE_SIZE)), COLOR_GREEN)


func _draw_collider(box : Rect2) -> void:
	# 淡绿填一层：读成“这块是碰撞体”，不抢字
	draw_rect(box, Color(COLOR_GREEN, 0.045), true)
	draw_rect(box, Color(0.02, 0.03, 0.02, 0.9), false, 5.0)
	draw_rect(box, COLOR_GREEN, false, 2.0)

	# 四个角往外挑一点，像调试视图里的选择框
	var arm := 8.0
	var corners := {
		box.position: Vector2(1, 1),
		Vector2(box.end.x, box.position.y): Vector2(-1, 1),
		box.end: Vector2(-1, -1),
		Vector2(box.position.x, box.end.y): Vector2(1, -1),
	}
	for corner in corners:
		var dir : Vector2 = corners[corner]
		draw_line(corner, corner + Vector2(dir.x * arm, 0), COLOR_GREEN, 2.0)
		draw_line(corner, corner + Vector2(0, dir.y * arm), COLOR_GREEN, 2.0)
		draw_rect(Rect2(corner + Vector2(-1.5, -1.5), Vector2(3, 3)), COLOR_GREEN, true)

	# 标签贴住框的右上角，再连一条短线过去
	var text := "collision  %s, %s" % [_fmt(_base_offset.x), _fmt(_base_offset.y)]
	var tag_size := FONT_CODE.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE)
	var tag_pos := Vector2(box.end.x - tag_size.x, box.position.y - 26.0)
	tag_pos.x = clampf(tag_pos.x, 24.0, size.x - 24.0 - tag_size.x)
	var tag_rect := Rect2(tag_pos - Vector2(6, 4), tag_size + Vector2(12, 8))
	draw_rect(tag_rect, Color(COLOR_BACK, 0.9), true)
	draw_rect(tag_rect, Color(COLOR_GREEN, 0.55), false, 1.0)
	draw_string(FONT_CODE, tag_pos + Vector2(0, FONT_CODE.get_ascent(TAG_SIZE) - 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_SIZE, COLOR_GREEN)
	draw_line(Vector2(box.end.x, box.position.y), Vector2(tag_pos.x + tag_size.x, tag_pos.y + tag_size.y + 4.0), Color(COLOR_GREEN, 0.45), 1.0)


func _draw_preview_tag() -> void:
	var tag_size := FONT_CODE.get_string_size(PREVIEW_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, PREVIEW_SIZE)
	var rect := Rect2(Vector2(24, 24), tag_size + Vector2(20, 10))
	draw_rect(rect, Color(COLOR_BACK, 0.55), true)
	draw_rect(rect, Color(COLOR_MUTED, 0.5), false, 1.0)
	draw_rect(Rect2(Vector2(rect.position.x + 8.0, rect.position.y + 6.0), Vector2(5, 5)), COLOR_GREEN, true)
	draw_string(FONT_CODE, Vector2(rect.position.x + 18.0, rect.position.y + 5.0 + FONT_CODE.get_ascent(PREVIEW_SIZE)), PREVIEW_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, PREVIEW_SIZE, COLOR_MUTED)


func _draw_build_tag() -> void:
	var tag_size := FONT_CODE.get_string_size(BUILD_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, BUILD_SIZE)
	var pos := Vector2(size.x - 24.0 - tag_size.x, size.y - 24.0 - FONT_CODE.get_ascent(BUILD_SIZE))
	draw_string(FONT_CODE, pos, BUILD_TAG, HORIZONTAL_ALIGNMENT_LEFT, -1, BUILD_SIZE, Color(COLOR_MUTED, 0.65))


func _fmt(value : float) -> String:
	var rounded := int(roundf(value))
	if rounded == 0:
		return "0"
	return "%+d" % rounded
