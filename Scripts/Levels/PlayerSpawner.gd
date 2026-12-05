class_name PlayerSpawner extends Marker2D

## 玩家生成器：关卡里摆这个标记，进关卡时在标记位置生成 Player。
## 关卡里已经手摆了一个 Player 时不再生成，但出生 / 复活点仍然读这里的坐标，
## Player 自己不再存一份。

const PLAYER_SCENE := preload("res://Scene/Player.tscn")

## 当前生成的玩家；还没生成时为 null
var player: Player = null

func _ready() -> void:
	spawn()

## 在标记位置生成玩家。关卡还在搭子节点时不允许 add_child，推迟到本帧结束再生成，
## 这时返回 null；玩家已经存在时直接返回它。
## 关卡里事先摆好的 Player 直接接管：不生成第二个，并把复活点仍指向本标记。
func spawn() -> Player:
	if is_instance_valid(player):
		return player

	var level := get_parent()
	if level == null:
		return null
	if not level.is_node_ready():
		spawn.call_deferred()
		return null

	var placed := _find_placed_player(level)
	if placed != null:
		player = placed
		player.spawner = self
		return player

	player = PLAYER_SCENE.instantiate() as Player
	# 规则语言里写 Player.collision，节点名固定住
	player.name = "Player"
	player.spawner = self
	# 先摆到出生点再进树：相机带 position_smoothing，如果在原点入树再挪过来，
	# 首帧会从原点平滑滑向出生点，开局那半秒镜头对着关卡外，看起来像画面空了一块
	player.global_position = global_position
	level.add_child(player)
	# 加子节点会排到最后；挪回生成器的位置，绘制层级和以前手摆 Player 时一致
	level.move_child(player, get_index())
	return player


## 找关卡里手摆的 Player（含嵌在其它节点下的情况）。本生成器还没造过玩家，
## 所以搜到的就是场景里预摆的那一个。
func _find_placed_player(root: Node) -> Player:
	for child in root.get_children():
		var found := child as Player
		if found != null:
			return found
		var nested := _find_placed_player(child)
		if nested != null:
			return nested
	return null
