class_name PlayerState
extends Node

## 状态基类：一个状态 = 场景里的一个 Node（挂在 PlayerStateMachine 下），
## 在检查器里把 state 选成对应枚举值即可，状态机 _ready 时自动认领。

@export var state : PlayerStateMachine.State = PlayerStateMachine.State.IDLE

var player_animation_sprite : AnimatedSprite2D
var machine : PlayerStateMachine
var player : Player

func enter() -> void:
	pass

func exit() -> void:
	pass

func unhandled_input(_event: InputEvent) -> void:
	pass

func physics_process(_delta : float) -> void:
	pass

# 请求切换：只发信号，不碰 current_state
func change_to(s : PlayerStateMachine.State) -> void:
	if machine == null:
		return
	machine.state_need_change.emit(machine.get_state(s))
