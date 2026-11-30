class_name Player extends CharacterBody2D

@onready var player_data: PlayerData = %PlayerData
@onready var player_state_machine : PlayerStateMachine = %PlayerStateMachine

func _ready() -> void:
	SetUp()

func SetUp() -> void:
	# 初始状态固定是待机（PlayerStateMachine.initial_state，默认 IDLE）
	player_state_machine.SetUp(self)

func _physics_process(delta: float) -> void:
	_apply_gravity(PlayerDataManager.get_gravity(player_data, get_gravity()), delta)
	_apply_player(delta)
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

# 处理左右移动
func _player_move(delta : float) -> void:
	var direction = get_move_axis()
	if direction:
		velocity.x = direction * PlayerDataManager.get_move_speed(player_data, is_sprinting())
	else:
		# 减速度是「每秒」的量，乘 delta 才不会一改帧率手感就变
		velocity.x = move_toward(velocity.x, 0.0, PlayerDataManager.get_deceleration(player_data) * delta)

# 施加重力
func _apply_gravity(gravity : Vector2, delta : float) -> void:
	if not is_on_floor():
		velocity += gravity * delta

# 跳跃：站在地上按一下才起跳（土狼时间/跳跃缓冲按共识删掉了）
func _player_jump() -> void:
	if not is_on_floor() or not wants_jump():
		return
	velocity.y = PlayerDataManager.get_jump_velocity(player_data)

func _apply_player(delta : float) -> void:
	_player_move(delta)
	_player_jump()
