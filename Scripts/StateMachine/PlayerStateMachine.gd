class_name PlayerStateMachine
extends Node

enum State {
	IDLE,
	WALK,
	RUN,
	JUMP,
	FALL,
	DEAD,
}

@export var initial_state : State = State.IDLE

var player : Player = null
var current_state : PlayerState = null
var player_animation_sprite : AnimatedSprite2D

signal state_need_change(new_state : PlayerState)

func _ready() -> void:
	state_need_change.connect(change_state)

# 注入 machine/player 给所有状态，然后进入初始状态（默认 IDLE 待机）
func SetUp(c_player : Player ,c_player_animation_sprite : AnimatedSprite2D) -> void:
	player = c_player
	player_animation_sprite = c_player_animation_sprite
	
	for child in get_children():
		if child is PlayerState:
			child.machine = self
			child.player = player
			child.player_animation_sprite = c_player_animation_sprite
	
	current_state = get_state(initial_state)
	if current_state != null:
		current_state.enter()

func change_state(new_state : PlayerState) -> void:
	if new_state == null or new_state == current_state:
		return
	var previous : PlayerState = current_state
	if previous != null:
		previous.exit()
	current_state = new_state
	current_state.enter()

func physics_process(delta : float) -> void:
	if current_state != null:
		current_state.physics_process(delta)

func unhandled_input(event : InputEvent) -> void:
	if current_state != null:
		current_state.unhandled_input(event)

# 枚举 -> 状态对象：现找子节点里 state 相同的那个。状态就 5 个，一次切换最多扫 5 下，不值得建表
func get_state(s : State) -> PlayerState:
	for child in get_children():
		if child is PlayerState and child.state == s:
			return child
	
	push_error("PlayerStateMachine: 没找到 %s 状态节点，检查子节点是否挂了对应脚本、state 是否选对" % String(State.keys()[s]).to_lower())
	return null
