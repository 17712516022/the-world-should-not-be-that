extends Node

## 全局事件总线（autoload）。
## 物件之间不互相拿引用，事件都从这里转一手：谁发生、谁需要就自己连信号。

## ---- 碰撞显示 ----
## 两套互相独立的显示来源，碰撞体只要命中任意一条就画出来：
##   1. 探针（peek）：玩家点子视口左上角的「显示碰撞」，亮一小会儿（PEEK_DURATION），
##      用完之后走冷却（PEEK_COOLDOWN），**不限制次数**——亮的是本关**所有**碰撞体；
##   2. IDE 选中（inspect）：在侧边栏点中某个碰撞体，只显示那一个，不限次数 ——
##      这是「看清你正在改的东西」，不是透视全图。
##
## 只影响绘制，不影响物理：没亮的时候碰撞照常生效。

## 一次探针亮多久（秒），以及用完之后要等多久才能再用（秒，从按下的那一刻开始算）。
## 用冷却而不是次数：次数会被玩家「省着用」，冷却只是让玩家等一会儿。
## 冷却跨关保留（进关不清零），开局默认就在冷却里，先等一轮才能用。
const PEEK_DURATION := 4.0
const PEEK_COOLDOWN := 14.0
## 探针刚点下时那一下「闪亮」的时长（秒）与过曝倍数：
## 前 FLASH_TIME 秒亮度从 FLASH_PEAK 掉回 1，之后才开始「逐渐熄灭」
const PEEK_FLASH_TIME := 0.12
const PEEK_FLASH_PEAK := 1.8
## 「逐渐熄灭」那段的曲线指数：>1 尾巴拖得长、最后收得干净
const PEEK_FADE_POWER := 1.35

## 探针正亮着（本关所有碰撞体都画出来）。由 use_peek() 打开，计时到点自动关。
var collision_display_visible: bool = false

## 探针的亮度包络：0 = 完全熄灭，1 = 正常，>1 = 过曝的闪亮。
## CollisionShape 每帧读它决定填充 / 描边的透明度，所以碰撞体是「闪一下再慢慢淡掉」，
## 而不是整两秒一个亮度然后突然消失。IDE 选中的那个不受它影响，恒为 1。
var peek_strength: float = 0.0

## 还要等几秒才能再用（0 = 可用）。不限制次数，只受这个冷却约束；
## 按钮每帧读它显示倒计时。初值给满 = 一进游戏默认不可用，冷却跨关保留。
var peek_cooldown_left: float = PEEK_COOLDOWN

## IDE 侧边栏选中的碰撞体：只显示这一个，不限次数。换关时清掉。
var inspect_target: Node = null

## 探针亮 / 灭。碰撞体和高亮层连这个信号重画。
signal collision_display_changed(visible: bool)
## 冷却开始 / 结束（left == 0 就是好了），按钮连它改文字和可用状态。
signal peek_cooldown_changed(left: float)
## 探针自己跑满了 PEEK_DURATION（不是被 cancel / 换关收掉的）。音效挂在这一条上，
## 换关那种中途收掉就不会听到「断电」声。
signal peek_expired()
## IDE 选中的碰撞体换了（可能是 null）。
signal inspect_target_changed(target: Node)

## 本次探针还剩几秒
var _peek_left: float = 0.0


func _ready() -> void:
	# 开局就在冷却里，所以这里不能直接关掉处理，交给下面判断
	_update_processing()


func _process(delta: float) -> void:
	# 亮度包络：先过曝闪一下，再逐渐熄灭
	if collision_display_visible:
		_peek_left -= delta
		if _peek_left <= 0.0:
			_end_peek(true)
		else:
			peek_strength = _peek_envelope(PEEK_DURATION - _peek_left)

	# 冷却：从按下的那一刻开始算，和探针亮着的时间重叠
	if peek_cooldown_left > 0.0:
		peek_cooldown_left = maxf(peek_cooldown_left - delta, 0.0)
		if peek_cooldown_left <= 0.0:
			peek_cooldown_changed.emit(0.0)

	_update_processing()


## 只有「探针亮着」或「冷却还在走」时才需要每帧处理
func _update_processing() -> void:
	set_process(collision_display_visible or peek_cooldown_left > 0.0)


## 探针的亮度曲线：前 PEEK_FLASH_TIME 秒从 PEEK_FLASH_PEAK 掉回 1（那一下闪），
## 之后按 PEEK_FADE_POWER 的曲线收到 0（逐渐熄灭）
func _peek_envelope(elapsed: float) -> float:
	if elapsed < PEEK_FLASH_TIME:
		return lerpf(PEEK_FLASH_PEAK, 1.0, elapsed / PEEK_FLASH_TIME)
	var rest := clampf((PEEK_DURATION - elapsed) / maxf(PEEK_DURATION - PEEK_FLASH_TIME, 0.001), 0.0, 1.0)
	return pow(rest, PEEK_FADE_POWER)


## 现在能不能开探针：没在亮着，而且冷却走完了
func can_use_peek() -> bool:
	return not collision_display_visible and peek_cooldown_left <= 0.0


## 点亮探针，亮 PEEK_DURATION 秒，然后进入 PEEK_COOLDOWN 的冷却。
## 冷却没走完 / 正在亮着时返回 false，调用方据此给反馈。
func use_peek() -> bool:
	if not can_use_peek():
		return false

	peek_cooldown_left = PEEK_COOLDOWN
	peek_cooldown_changed.emit(peek_cooldown_left)

	_peek_left = PEEK_DURATION
	# 起手就是最亮那一下，别等第一帧 _process
	peek_strength = PEEK_FLASH_PEAK
	set_process(true)
	if not collision_display_visible:
		collision_display_visible = true
		collision_display_changed.emit(true)
	return true


## natural = 自己跑满时间（会额外播 peek_expired，用于那声断电）；
## 换关 / 重启关卡那种中途收掉传 false，安静收场。
## 注意冷却不在这里清：探针灭了，冷却可能还在走。
func _end_peek(natural: bool = false) -> void:
	var was_on := collision_display_visible
	_peek_left = 0.0
	peek_strength = 0.0
	if was_on:
		collision_display_visible = false
		collision_display_changed.emit(false)
	if natural and was_on:
		peek_expired.emit()
	_update_processing()


## 立刻收掉正在亮的探针（换关时用），冷却照走
func cancel_peek() -> void:
	_end_peek(false)


## 重置成每关开始的样子：收掉正在亮的探针，**冷却不动**（跨关保留：
## 上一关刚用完就进下一关，还是要等完剩下的秒数）。LevelFlow 每次进关 / 重启都会调。
func reset_peek() -> void:
	_end_peek(false)
	# 没有改动冷却，只是把当前值同步给按钮（它可能刚被创建 / 换过场景）
	peek_cooldown_changed.emit(peek_cooldown_left)
	_update_processing()


## 这个碰撞体现在该不该画：探针亮着，或者它是 IDE 里选中的那一个
func is_collision_shown(collider: Node) -> bool:
	if collision_display_visible:
		return true
	if inspect_target == null or not is_instance_valid(inspect_target):
		return false
	return inspect_target == collider


## IDE 选中 / 取消选中某个碰撞体（传 null 取消）
func set_inspect_target(node: Node) -> void:
	if inspect_target == node:
		return
	inspect_target = node
	inspect_target_changed.emit(node)

## 有物体进入某个出口/交互区域（Exit 的判定区域）
signal player_enter_exit(body: Node2D)

## 玩家站在交互区域里按下了 interact（默认 E）。
## target 是被交互的物件（比如 Exit 自己的节点），具体做什么由接信号的地方决定。
signal player_interact(body: Node2D, target: Node2D)

## 开关被玩家按 E 切换。is_on 是切换后的状态，switch_node 是开关自己。
signal switch_toggled(is_on: bool, switch_node: Node2D)

## 压力板状态变化：pressed 为真表示有物理物体压上去，body 是触发变化的那一个。
signal pressure_plate_changed(pressed: bool, plate: Node2D, body: Node2D)

## 玩家拾取了钥匙（一关只放一把，不区分编号）。
signal key_picked(key_node: Node2D)

## 玩家碰到伤害区。复活由 Player 自己处理，伤害区不直接改玩家状态。
signal player_hit_hazard(body: Node2D, hazard: Node2D)

## 激发区域开始 / 结束一次激发。zone 是 TriggerZone 自己。
## 只有玩家和 Area2D 能激发，每次激发固定持续 TriggerZone.active_duration（默认 5 秒）。
signal zone_activated(zone: Node2D)
signal zone_deactivated(zone: Node2D)

## 提示牌被靠近，要求显示一段文字。提示牌自己也会画世界内气泡，这个信号留给以后的对话框。
signal hint_requested(text: String, sign_node: Node2D)
