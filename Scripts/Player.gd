class_name Player extends CharacterBody2D

const BULLET_SCENE : PackedScene = preload("res://Scene/bullet.tscn")

@onready var player_data: PlayerData = %PlayerData
@onready var player_state_machine : PlayerStateMachine = %PlayerStateMachine
@onready var player_animated_sprite_2d: AnimatedSprite2D = $PlayerAnimatedSprite2D
@onready var bullet_position: Marker2D = %BulletPosition

## 枪口位置（角色局部坐标，按朝向镜像后跟着 scale 一起放大）
@export var muzzle_offset : Vector2 = Vector2(6.0, -3.0)

## 土狼时间还剩多少秒：站在地上时一直是满的，离开地面后才开始倒数
var _coyote_left : float = 0.0
## 跳跃缓冲还剩多少秒：按下跳跃时灌满，之后倒数
var _jump_buffer_left : float = 0.0
## 生成自己的生成器：复活位置直接读它的坐标，玩家不再自己存一份出生点
var spawner : Node2D = null
## 复活后的无敌时间还剩多少秒，避免刚回来又被同一片伤害区连续判定
var _invulnerable_left : float = 0.0
## 当前朝向：1 = 右，-1 = 左。发射子弹沿这个方向飞
var _facing : int = 1

func _ready() -> void:
	PlayerDataManager.reset_level_progress()
	EventBus.player_hit_hazard.connect(_on_player_hit_hazard)
	SetUp()

func SetUp() -> void:
	# 初始状态固定是待机（PlayerStateMachine.initial_state，默认 IDLE）
	player_state_machine.SetUp(self,player_animated_sprite_2d)

func _physics_process(delta: float) -> void:
	# 死亡表现期间整帧冻结：不读输入、不加重力、不移动；计时和表现由 DEAD 状态自己走
	if is_dead():
		return

	if _invulnerable_left > 0.0:
		_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	_apply_gravity(PlayerDataManager.get_gravity(player_data, get_gravity()), delta)
	_update_jump_windows(delta)
	_apply_player(delta)
	# 按 F 发射子弹，子弹只飞不结算伤害
	if KeysUnit.wants_shoot():
		_shoot()
	move_and_slide()
	# 状态机放在 move_and_slide() 之后 —— 状态里读到的 is_on_floor() 才是本帧结果
	player_state_machine.physics_process(delta)

func _unhandled_input(event: InputEvent) -> void:
	player_state_machine.unhandled_input(event)

func get_move_axis() -> float:
	return KeysUnit.get_move_axis()

func is_sprinting() -> bool:
	return KeysUnit.is_sprinting()

func wants_jump() -> bool:
	return KeysUnit.wants_jump()

# 外部（UI / 测试 / 触发器）想切状态时走这里，不要自己去拿状态对象
func transition_to(s : PlayerStateMachine.State) -> void:
	player_state_machine.state_need_change.emit(player_state_machine.get_state(s))

## 伤害区判定用：复活后有一小段无敌时间；死亡表现期间同样不重复判定
func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0 or is_dead()

## 状态机是不是停在 DEAD：死亡表现没结束前，物理整帧跳过
func is_dead() -> bool:
	var current := player_state_machine.current_state
	return current != null and current.state == PlayerStateMachine.State.DEAD

## 伤害区广播后由玩家自己处理：切到 DEAD，死亡表现和复活都由 PlayerDeadState 负责
func _on_player_hit_hazard(body : Node2D, _hazard : Node2D) -> void:
	if body != self or is_invulnerable():
		return
	transition_to(PlayerStateMachine.State.DEAD)

## 回到关卡出生点（生成器所在的位置）。已编译的规则和代码都不动，只是把角色放回去
func respawn() -> void:
	if _invulnerable_left > 0.0:
		return

	if spawner != null:
		global_position = spawner.global_position
	velocity = Vector2.ZERO
	_coyote_left = 0.0
	_jump_buffer_left = 0.0
	_invulnerable_left = 0.5
	AudioManager.play(AudioManager.Sound.Respawn, -8.0)

	# 切回 IDLE 时 DEAD 状态会在 exit() 里把震屏用过的相机 offset 还原
	transition_to(PlayerStateMachine.State.IDLE)

	var camera := get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()
	_blink()

## 复活后的闪两下，让玩家知道刚刚被送回来了
func _blink() -> void:
	player_animated_sprite_2d.modulate = Color.WHITE
	var tween := create_tween()
	for i in 3:
		tween.tween_property(player_animated_sprite_2d, "modulate:a", 0.3, 0.08)
		tween.tween_property(player_animated_sprite_2d, "modulate:a", 1.0, 0.08)

# 处理左右移动
func _player_move(delta : float) -> void:
	var direction = get_move_axis()
	if not is_zero_approx(direction):
		# 素材默认朝右：只有往左走才翻转；停下时不改，保持最后朝向
		player_animated_sprite_2d.flip_h = direction < 0.0
		_facing = -1 if direction < 0.0 else 1
		velocity.x = direction * PlayerDataManager.get_move_speed(player_data, is_sprinting())
	else:
		# 减速度是「每秒」的量，乘 delta 才不会一改帧率手感就变
		velocity.x = move_toward(velocity.x, 0.0, PlayerDataManager.get_deceleration(player_data) * delta)

## 朝当前朝向打一发子弹：放在玩家同一层，跟着关卡一起换掉
func _shoot() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var bullet := BULLET_SCENE.instantiate() as Bullet
	parent.add_child(bullet)
	bullet.global_position = bullet_position.global_position
	bullet.launch(Vector2(_facing, 0.0))
	# 音高略抖，连按 F 时不会像复读机
	AudioManager.play(AudioManager.Sound.Shoot, -10.0, randf_range(0.94, 1.06))

# 施加重力
func _apply_gravity(gravity : Vector2, delta : float) -> void:
	if not is_on_floor():
		velocity += gravity * delta

## 土狼时间 / 跳跃缓冲的计时都在这里推进，_player_jump() 只看结果。
## 用的 is_on_floor() 是上一帧 move_and_slide() 的结果，和起跳判断保持同一份。
func _update_jump_windows(delta : float) -> void:
	if is_on_floor():
		_coyote_left = PlayerDataManager.get_coyote_time(player_data)
	else:
		_coyote_left = maxf(_coyote_left - delta, 0.0)

	if wants_jump():
		_jump_buffer_left = PlayerDataManager.get_jump_buffer_time(player_data)
	else:
		_jump_buffer_left = maxf(_jump_buffer_left - delta, 0.0)

## 起跳：站在地上，或者刚离开地面还在土狼窗口里。
## 跳跃键可以提前按（缓冲），落地那一帧就会起跳。起跳后两个窗口都清空，防止连跳。
func _player_jump() -> void:
	if _jump_buffer_left <= 0.0:
		return
	if not is_on_floor() and _coyote_left <= 0.0:
		return
	velocity.y = PlayerDataManager.get_jump_velocity(player_data)
	_jump_buffer_left = 0.0
	_coyote_left = 0.0
	AudioManager.play(AudioManager.Sound.Jump, -6.0)

func _apply_player(delta : float) -> void:
	_player_move(delta)
	_player_jump()
