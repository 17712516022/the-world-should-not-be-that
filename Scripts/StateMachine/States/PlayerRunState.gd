class_name PlayerRunState
extends PlayerState

func enter() -> void:
	player_animation_sprite.play("Walk")

func physics_process(_delta : float) -> void:
	if not player.is_on_floor():
		change_to(PlayerStateMachine.State.JUMP if player.velocity.y < 0.0 else PlayerStateMachine.State.FALL)
		return

	if player.velocity.y < 0.0:
		change_to(PlayerStateMachine.State.JUMP)
		return

	if absf(player.velocity.x) <= 1.0:
		change_to(PlayerStateMachine.State.IDLE)
		return

	if not player.is_sprinting():
		change_to(PlayerStateMachine.State.WALK)
