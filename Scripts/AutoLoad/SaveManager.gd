extends Node

## 存档（autoload：SaveManager）。
## 现在只记一件事：玩家当前在第几关。关卡表在 LevelFlow 里，
## 这里存序号 + 路径：序号用来快速恢复，路径用来在关卡列表顺序改动后还能找回同一关。
##
## 标题点「开始游戏」= 从第 1 关重新开始（进关时把存档覆盖成第 1 关）；
## 点「继续游戏」= 从存档那一关进。
## 存档文件在 user://save.cfg（Windows 上在 AppData 的 Godot 用户目录里）。

const SAVE_PATH := "user://save.cfg"
const SECTION := "progress"
const KEY_INDEX := "level_index"
const KEY_PATH := "level_path"

## 存档里的关卡。没有存档时 level_index 为 -1。
var level_index: int = -1
var level_path: String = ""

## 标题点按钮后留给下一个游戏场景的起点。-1 表示没点过，按场景里摆的关卡走。
var _pending_index: int = -1
var _pending_path: String = ""

## 从标题进来的方式，留给游戏场景的入场过场用：
##   &"boot" = 开始游戏 / 继续游戏（CRT 开机 + 雪花锁相），&"pick" = 关卡选择（预览放大）。
## 空 = 不是从标题进来的（比如直接 F6 跑 test.tscn），入场过场不播。
var _entry_kind: StringName = &""


func _ready() -> void:
	reload()


## 有存档才能点「继续游戏」
func has_save() -> bool:
	return level_index >= 0 and not level_path.is_empty()


## 从磁盘读一遍存档。读不到 / 读坏了就当没有存档。
func reload() -> void:
	level_index = -1
	level_path = ""

	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		return

	level_index = int(config.get_value(SECTION, KEY_INDEX, -1))
	level_path = str(config.get_value(SECTION, KEY_PATH, ""))
	if level_index < 0 or level_path.is_empty():
		level_index = -1
		level_path = ""


## 进入某一关时调用：把当前关卡写进存档。
func save_level(index: int, path: String) -> void:
	if index < 0 or path.is_empty():
		return
	level_index = index
	level_path = path

	var config := ConfigFile.new()
	config.set_value(SECTION, KEY_INDEX, index)
	config.set_value(SECTION, KEY_PATH, path)
	# 存档失败只在输出里提示，不挡玩家继续玩
	if config.save(SAVE_PATH) != OK:
		push_warning("SaveManager: 存档写入失败 %s" % SAVE_PATH)


## 标题点「开始游戏」：从第 1 关开始，进关时会把存档覆盖成第 1 关。
func begin_new_game() -> void:
	_entry_kind = &"boot"
	_pending_index = 0
	_pending_path = ""


## 标题点「继续游戏」：从存档那一关开始。
## 入口体验和「开始游戏」一致，所以同样记成 boot（开机亮线 + 雪花锁相）。
func begin_continue() -> void:
	_entry_kind = &"boot"
	_pending_index = level_index
	_pending_path = level_path


## 标题「关卡选择」：从指定的某一关开始（索引按 LevelFlow.LEVELS 的顺序）。
## 进关时 LevelFlow 会把存档覆盖成这一关，和「开始游戏」一样算一局新进度。
func begin_level(index: int) -> void:
	if index < 0:
		return
	_entry_kind = &"pick"
	_pending_index = index
	_pending_path = ""


## 游戏场景读走「从哪个入口进来的」，读完清空。空表示不是从标题进的。
func take_entry_kind() -> StringName:
	var kind := _entry_kind
	_entry_kind = &""
	return kind


## 游戏场景读走起点并清空，避免以后换场景又按旧值跳关。
## 返回 { "index": int, "path": String }，index 为 -1 表示没有指定起点。
func consume_pending_start() -> Dictionary:
	var start := {"index": _pending_index, "path": _pending_path}
	_pending_index = -1
	_pending_path = ""
	return start
