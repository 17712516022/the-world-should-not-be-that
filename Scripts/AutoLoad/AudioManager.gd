extends Node

## 全局音频管理器（autoload）。
## 总线分三层：Master（总音量）、Music（音乐）、SFX（音效），
## 所有声音都从这一处播，别的地方不要自己挂 AudioStreamPlayer。
##
## 用法：
##   AudioManager.play(AudioManager.Sound.Jump)
##   AudioManager.play(AudioManager.Sound.Footstep, -6.0, randf_range(0.9, 1.1))
##   AudioManager.master_volume = 0.5
##
## 加新音效：在 Sound 里加一个名字，再在 SOUND_PATHS 里写 res:// 路径，别处不用改。

## 游戏里会用到的音效。枚举名就是调用时写的名字，路径统一放在 SOUND_PATHS。
enum Sound {
	UiClick,
	UiHover,
	UiConfirm,
	UiCancel,
	UiError,
	CompileSuccess,
	CompileFail,
	Jump,
	Footstep,
	Death,
	Respawn,
	KeyPick,
	ExitOpen,
	SwitchOn,
	SwitchOff,
	PressurePlateDown,
	PressurePlateUp,
	Interact,
	Blocked,
	Hint,
	Typing,
	Shoot,
	BulletHit,
	CollisionPeek,
	CollisionPeekEnd,
}

## 音频枚举 → 音频路径。加新声音只动这里。
const SOUND_PATHS: Dictionary = {
	Sound.UiClick: "res://Audio/400 Sounds Pack/UI/select_1.wav",
	Sound.UiHover: "res://Audio/400 Sounds Pack/UI/sci_fi_hover.wav",
	Sound.UiConfirm: "res://Audio/400 Sounds Pack/UI/synth_confirmation.wav",
	Sound.UiCancel: "res://Audio/400 Sounds Pack/UI/cancel.wav",
	Sound.UiError: "res://Audio/400 Sounds Pack/UI/synth_error.wav",
	Sound.CompileSuccess: "res://Audio/400 Sounds Pack/Musical Effects/8_bit_level_complete.wav",
	Sound.CompileFail: "res://Audio/400 Sounds Pack/Musical Effects/8_bit_negative.wav",
	Sound.Jump: "res://Audio/400 Sounds Pack/Retro/jump.wav",
	Sound.Footstep: "res://Audio/400 Sounds Pack/Footsteps/digital/digital_footstep_grass_1.wav",
	Sound.Death: "res://Audio/400 Sounds Pack/Retro/hurt.wav",
	Sound.Respawn: "res://Audio/400 Sounds Pack/Musical Effects/8_bit_level_start.wav",
	Sound.KeyPick: "res://Audio/400 Sounds Pack/Items/keys_jingling.wav",
	Sound.ExitOpen: "res://Audio/400 Sounds Pack/Environment/door_open.wav",
	Sound.SwitchOn: "res://Audio/400 Sounds Pack/UI/toggle_on.wav",
	Sound.SwitchOff: "res://Audio/400 Sounds Pack/UI/toggle_off.wav",
	Sound.PressurePlateDown: "res://Audio/96 Extra SFX/stone_on_stone.wav",
	Sound.PressurePlateUp: "res://Audio/96 Extra SFX/stone_scrape.wav",
	Sound.Interact: "res://Audio/400 Sounds Pack/Other/snap.wav",
	Sound.Blocked: "res://Audio/400 Sounds Pack/Retro/undesired_effect.wav",
	Sound.Hint: "res://Audio/96 Extra SFX/page_turn.wav",
	Sound.Typing: "res://Audio/400 Sounds Pack/Other/keyboard_typing.wav",
	Sound.Shoot: "res://Audio/400 Sounds Pack/Weapons/shot_muffled.wav",
	Sound.BulletHit: "res://Audio/400 Sounds Pack/Retro/explosion_quick.wav",
	Sound.CollisionPeek: "res://Audio/400 Sounds Pack/UI/sci_fi_select_big.wav",
	Sound.CollisionPeekEnd: "res://Audio/400 Sounds Pack/Retro/power_down.wav",
}

const MASTER_BUS := "Master"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"

## 音效同时最多响几个，超出后复用最早的那个通道。
const SFX_VOICES := 12

## 全局背景音乐：目前只有一首，标题和关卡共用。AudioManager 是 autoload，
## 换场景时它不会重建，所以音乐不会从头再来。
const BGM_PATH := "res://Audio/BGM/Corrupted Pixel World.mp3"
## 音乐叠在 Music 总线上的相对音量；比总线低一档，垫在音效下面
const BGM_VOLUME_DB := -6.0

## 线性音量，0~1。总音量作用在 Master 总线上，音乐 / 音效各管各的总线。
var master_volume: float = 1.0:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
		_apply_bus_volume(MASTER_BUS, master_volume)

var music_volume: float = 0.8:
	set(value):
		music_volume = clampf(value, 0.0, 1.0)
		_apply_bus_volume(MUSIC_BUS, music_volume)

var sfx_volume: float = 1.0:
	set(value):
		sfx_volume = clampf(value, 0.0, 1.0)
		_apply_bus_volume(SFX_BUS, sfx_volume)

var _sfx_players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _stream_cache: Dictionary = {}
var _music_player: AudioStreamPlayer
var _music_looping: bool = false

func _ready() -> void:
	_ensure_bus(MASTER_BUS)
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)
	# setter 只在赋值时执行，这里把初始值真正写进总线。
	_apply_bus_volume(MASTER_BUS, master_volume)
	_apply_bus_volume(MUSIC_BUS, music_volume)
	_apply_bus_volume(SFX_BUS, sfx_volume)
	_create_players()
	# 从启动就开始放，标题和关卡之间不断档
	play_music(BGM_PATH, true, BGM_VOLUME_DB)

## 播一个音效（走 SFX 总线）。volume_db 是叠加在总线音量上的相对音量，pitch 是音高倍数。
## 同一个音效可以叠着响，互不打断；超过 SFX_VOICES 个时复用最早的那一路。
func play(sound: Sound, volume_db: float = 0.0, pitch: float = 1.0) -> AudioStreamPlayer:
	var stream := _load_sound(sound)
	if stream == null:
		return null
	if _sfx_players.is_empty():
		_create_players()
	var player := _get_free_sfx_player()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(pitch, 0.01)
	player.play()
	return player

## 播背景音乐（走 Music 总线）。loop 为真时放到结尾会自己接上：
## 导入设置里开了循环的话流自己接，没开就靠 finished 重播。
func play_music(path: String, loop: bool = true, volume_db: float = 0.0) -> void:
	var stream := _load_stream(path)
	if stream == null:
		return
	if not _music_player:
		_create_players()
	_music_looping = loop
	_music_player.stream = stream
	_music_player.volume_db = volume_db
	_music_player.play()

func stop_music() -> void:
	_music_looping = false
	if _music_player:
		_music_player.stop()

## 切场景前想让所有声音立刻停下时用。
func stop_all() -> void:
	stop_music()
	for player in _sfx_players:
		player.stop()

func _create_players() -> void:
	if not _music_player:
		_music_player = AudioStreamPlayer.new()
		_music_player.name = "MusicPlayer"
		_music_player.bus = MUSIC_BUS
		_music_player.finished.connect(_on_music_finished)
		add_child(_music_player)
	if _sfx_players.is_empty():
		for i in SFX_VOICES:
			var player := AudioStreamPlayer.new()
			player.name = "SfxPlayer%d" % i
			player.bus = SFX_BUS
			add_child(player)
			_sfx_players.append(player)

func _get_free_sfx_player() -> AudioStreamPlayer:
	for player in _sfx_players:
		if not player.playing:
			return player
	var reused := _sfx_players[_next_voice]
	_next_voice = (_next_voice + 1) % _sfx_players.size()
	reused.stop()
	return reused

func _load_sound(sound: Sound) -> AudioStream:
	var path: String = SOUND_PATHS.get(sound, "")
	if path.is_empty():
		push_warning("AudioManager: Sound %d 没有对应路径" % sound)
		return null
	return _load_stream(path)

func _load_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path]
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("AudioManager: 加载音频失败 %s" % path)
		return null
	_stream_cache[path] = stream
	return stream

func _on_music_finished() -> void:
	if _music_looping and _music_player.stream != null:
		_music_player.play()

## 总线不存在就建出来（工程里有 default_bus_layout.tres 时这里只是查一遍）。
func _ensure_bus(bus_name: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index != -1:
		return index
	index = AudioServer.bus_count
	AudioServer.add_bus(index)
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, MASTER_BUS)
	return index

func _apply_bus_volume(bus_name: String, linear: float) -> void:
	var index := _ensure_bus(bus_name)
	AudioServer.set_bus_mute(index, linear <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
