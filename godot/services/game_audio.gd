class_name GameAudio
extends Node
## Six bounded tap voices, a priority cue and crossfading music loops.
## All streams share a limiter. The effects submix is independent of music.
const RATE := 22050
const CUES := {
	"critical": [520, 780, 1040], "buy": [220, 277, 330], "upgrade": [330, 440, 554, 660],
	"skin": [523, 784, 659, 1046], "chest": [293, 440, 587],
	"achievement": [392, 494, 587, 784, 988], "streak": [523, 659, 784, 1046],
	"win": [392, 523, 659, 784], "loss": [220, 140], "event": [300, 450],
	"frenzy": [440, 554, 659, 880], "bonus": [330, 415, 523, 659]
}
const REWARDS := {
	"regular": preload("res://motion/audio/wood.wav"),
	"silver": preload("res://motion/audio/silver.wav"),
	"golden": preload("res://motion/audio/gold.wav"),
	"flush": preload("res://motion/audio/flush.wav")
}
const TAP_IDS := ["classic", "deep", "deep_alt", "small"]
# Trim the quiet lead-ins of Deep and Small at playback, retaining the original MP3s.
const TAP_OFFSETS := [0.0, 0.086, 0.0, 0.275]
const TRACKS := ["tiles", "water"]
const TRACK_DB := [-8.0, -6.0]
const SPA_ROOM := "neon_arcade_stall"
const LIMIT_DB := -3.0
const TAP_DB := -15.0
const MUTE_DB := -80.0

var taps: Array[AudioStream] = []
var voices: Array[AudioStreamPlayer] = []
var stems: Array[AudioStreamPlayer] = []
var cues: Dictionary[String, AudioStreamWAV] = {}
var cursor := 0
var variant := 0
var game: GameSession
var frenzy := false
var event := false
var _mix_bus: StringName
var _sfx_bus: StringName
var _spa: AudioStreamPlayer
var _whistle: AudioStreamPlayer
var _cue_player: AudioStreamPlayer
var _cue_priority := 0
var _achievement_pending := false
var _reward_active := false
var _reveal_at := 0.0
var _sfx_level := -1
var _music_level := -1
var _track := -1
var _fade: Tween
var _suspended := false

func setup(session: GameSession) -> void:
	game = session
	game.tapped.connect(_tap)
	game.trial_tapped.connect(_feedback.bind(false))
	if AudioServer.get_driver_name() != "Dummy":
		_setup_mix()

func _setup_mix() -> void:
	_mix_bus = _bus("Mix", &"Master")
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = LIMIT_DB
	AudioServer.add_bus_effect(AudioServer.get_bus_index(_mix_bus), limiter)
	_sfx_bus = _bus("Effects", _mix_bus)
	for id: String in TAP_IDS:
		taps.append(load("res://assets/P0_audio/farts/fart_%s.mp3" % id) as AudioStream)
	for i: int in 6:
		voices.append(_player(_sfx_bus, TAP_DB))
	for key: String in CUES:
		cues[key] = _samples(CUES[key])
	_cue_player = _player(_sfx_bus)
	_cue_player.finished.connect(_after_cue)
	_spa = _player(_sfx_bus, -7.0)
	_whistle = _player(_sfx_bus, -10.0)
	for track: String in TRACKS:
		stems.append(_player(_mix_bus, MUTE_DB))
	game.completed.connect(_action)
	game.event_resolved.connect(_resolved)
	game.achievement_unlocked.connect(_unlocked)
	game.audio_preview.connect(_cue.bind("buy"))
	game.changed.connect(sync)
	sync()

func _bus(kind: String, destination: StringName) -> StringName:
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	var id := StringName("%s_%s" % [kind, get_instance_id()])
	AudioServer.set_bus_name(index, id)
	AudioServer.set_bus_send(index, destination)
	return id

func _exit_tree() -> void:
	for bus: StringName in [_sfx_bus, _mix_bus]:
		if bus != &"":
			var index := AudioServer.get_bus_index(bus)
			if index > 0: AudioServer.remove_bus(index)

func _player(bus: StringName, db: float = 0.0) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	player.volume_db = db
	add_child(player)
	return player

func _samples(notes: Array) -> AudioStreamWAV:
	var count := int(notes.size() * 0.075 * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t := float(i) / RATE
		var u := t / 0.075
		var envelope := minf(1.0, fposmod(u, 1.0) * 12.0) * pow(1.0 - fposmod(u, 1.0), 2)
		var value := sin(t * TAU * notes[floori(u)]) * envelope * 0.36
		data.encode_s16(i * 2, roundi(value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

# Short rising whistle with a soft attack and a fading, slightly detuned overtone.
func _stadium_cue() -> AudioStreamWAV:
	var data := PackedByteArray()
	var duration := 0.44
	var phase := 0.0
	var count := roundi(RATE * duration)
	data.resize(count * 2)
	for i: int in count:
		var t := float(i) / RATE
		phase += TAU * (640.0 + 300.0 * smoothstep(0.0, 0.12, t) + 10.0 * sin(TAU * t * 9.0)) / RATE
		var env := smoothstep(0.0, 0.055, t) * (1.0 - smoothstep(0.22, duration, t))
		var sample := env * (sin(phase) + 0.35 * sin(phase * 1.49) + 0.12 * sin(phase * 2.0))
		data.encode_s16(i * 2, roundi(sample * 9500.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

func _sync_spa() -> void:
	var active: bool = not _suspended and _sfx_level > 0 and game.save.currentWorldId == SPA_ROOM \
			and game.save.roomVariants.get(SPA_ROOM, 0) == 1
	if active and not _spa.playing:
		if not game.progress.rooms.status(SPA_ROOM).complete: return
		if not _spa.stream: _spa.stream = load("res://motion/audio/spa.ogg") as AudioStream
		_spa.play()
	elif not active and _spa.playing:
		_spa.stop()

## Legacy saves may still select the decoration-only Aurora track.
## Fall back for playback and the selector without changing the saved index.
static func active_track(index: int) -> int:
	return index if index >= 0 and index < TRACKS.size() else 0

func sync() -> void:
	if not _cue_player: return
	var settings: Dictionary = game.save.settings
	var level: int = settings.sfxVolume if settings.sfx else 0
	if _sfx_level != level:
		_sfx_level = level
		if level == 0: _stop_effects()
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(_sfx_bus), _volume_db(level))
	_sync_spa()
	var fast: bool = game.economy.frenzy_until > game.now
	var active: bool = game.save.activeEvent != null
	if fast and not frenzy: _cue("frenzy")
	if active and not event: _cue("event")
	var music: int = settings.musicVolume if settings.music else 0
	var track := active_track(settings.musicTrack)
	if _music_level != music or _track != track or fast != frenzy or active != event:
		_music_level = music
		_track = track
		frenzy = fast
		event = active
		_mix_music()

func _volume_db(level: int) -> float:
	return linear_to_db(level * 0.01) if level > 0 else MUTE_DB

func _mix_music() -> void:
	if _fade: _fade.kill()
	if _music_level == 0:
		for stem: AudioStreamPlayer in stems:
			stem.stop()
			stem.volume_db = MUTE_DB
		return
	_fade = create_tween().set_parallel()
	for i: int in stems.size():
		var stem := stems[i]
		if i == _track:
			var emphasis := -2.0 if _reward_active or event else (1.5 if frenzy else 0.0)
			var db: float = TRACK_DB[i] + _volume_db(_music_level) + emphasis
			if not stem.playing and not stem.stream_paused:
				if not stem.stream:
					stem.stream = load("res://motion/audio/%s.ogg" % TRACKS[i]) as AudioStream
				stem.play()
				stem.stream_paused = _suspended
			_fade.tween_property(stem, "volume_linear", db_to_linear(db), 0.22)
		elif stem.playing or stem.stream_paused:
			_fade.tween_property(stem, "volume_linear", db_to_linear(MUTE_DB), 0.22)
			_fade.tween_callback(stem.stop).set_delay(0.23)

func _tap(result: Dictionary) -> void:
	_feedback(result.crit)

func _feedback(critical: bool) -> void:
	if game.save.settings.haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(20 if critical else 8)
	if _sfx_level <= 0 or _suspended: return
	var player := voices[cursor]
	player.stream = taps[variant]
	player.pitch_scale = randf_range(0.94, 1.06)
	player.play(TAP_OFFSETS[variant])
	cursor = (cursor + 1) % voices.size()
	variant = (variant + 1) % taps.size()
	if critical: _cue("critical", 1)

func _action(action: String, id: String) -> void:
	match action:
		"buy": _cue("buy" if game.economy.income.generators.has(id) else "upgrade", 3)
		"buy_auto": _cue("upgrade", 3)
		"chest_buy": _cue("chest", 3)
		"buy_skin": _cue("skin", 3)
		"vault_exchange", "vault_claim": _cue("bonus", 3)
		"streak": _cue(action, 3)
		"flush": _reward("flush")
		"chest_open": _reward(id)
		"achievement", "daily", "daily_chest", "bathroom", "mission", "offline", "double_offline", "dump_claim":
			_cue("bonus", 3)

func _reward(tier: String) -> void:
	if _sfx_level <= 0 or _suspended: return
	_whistle.stop()
	if tier == "flush" and game.save.currentWorldId == "stadium_loo" and game.progress.rooms.status().complete:
		if not _whistle.stream: _whistle.stream = _stadium_cue()
		_whistle.play()
	_reward_active = true
	_mix_music()
	_cue_priority = 6
	_cue_player.stream = REWARDS[tier]
	_reveal_at = 1.35 if tier == "flush" else 1.18
	var reduced: bool = game.save.settings.reducedMotion
	_cue_player.volume_db = -6.0 if reduced else -1.0
	_cue_player.play(_reveal_at if reduced else 0.0)

func skip_reward() -> void:
	if _reward_active and _cue_player.playing and _cue_player.get_playback_position() < _reveal_at:
		_cue_player.seek(_reveal_at)

func end_reward() -> void:
	if _reward_active:
		_whistle.stop()
		_cue_player.stop()
		_after_cue()

func _resolved(_event: String, success: bool, _gtp: int, _points: Big) -> void:
	_cue("win" if success else "loss", 5)

func _unlocked(_id: String) -> void:
	# Several unlocks can arrive before completed/event_resolved in the same frame.
	if _sfx_level <= 0 or _suspended or _achievement_pending: return
	_achievement_pending = true
	_try_achievement.call_deferred()

func _try_achievement() -> void:
	if _achievement_pending and not _cue_player.playing:
		_achievement_pending = false
		_cue("achievement", 4)

func _after_cue() -> void:
	_cue_priority = 0
	if _reward_active:
		_reward_active = false
		_mix_music()
	_try_achievement()

func _cue(key: String, priority: int = 2) -> void:
	if _sfx_level <= 0 or _suspended: return
	if _cue_player.playing and _cue_priority > priority: return
	_cue_priority = priority
	_cue_player.volume_db = -3.0
	_cue_player.stream = cues[key]
	_cue_player.play()

func _stop_effects() -> void:
	# AudioStreamPlayer.stop() fades outstanding voices in the audio thread,
	# including when the game is rendering at only 15 or 30 frames per second.
	for player: AudioStreamPlayer in voices: player.stop()
	_spa.stop()
	_whistle.stop()
	_cue_player.stop()
	_achievement_pending = false
	_after_cue()

func suspend(paused: bool) -> void:
	_suspended = paused
	for player: AudioStreamPlayer in stems:
		if player.playing or player.stream_paused: player.stream_paused = paused
	if not _cue_player: return
	if paused: _stop_effects()
	else: _sync_spa()

func shutdown() -> void:
	if not _cue_player: return
	_suspended = true
	_music_level = 0
	_stop_effects()
	_mix_music()
	# The mixer releases stopped playbacks asynchronously, including Vorbis decoders.
	await get_tree().create_timer(0.12, true, false, true).timeout
