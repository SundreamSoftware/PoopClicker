class_name GameAudio
extends Node
## Generate short mono cues and loopable stems once. Godot mixes the cached samples.
const RATE := 22050
const CUES := {
	"critical":[520,780,1040], "buy":[220,277,330], "achievement":[392,494,587,784,988],
	"flush":[196,247,311,392,494], "streak":[523,659,784,1046], "win":[392,523,659,784],
	"loss":[220,140], "event":[300,450], "frenzy":[440,554,659,880], "tap":[180,120],
	"bonus":[330,415,523,659]
}
var taps: Array[AudioStream] = []
var voices: Array[AudioStreamPlayer] = []
var stems: Array[AudioStreamPlayer] = []
var cues: Dictionary[String,AudioStreamWAV] = {}
var cursor := 0
var variant := 0
var game: GameSession
var frenzy := false
var event := false

func setup(session: GameSession) -> void:
	game = session
	game.tapped.connect(_tap)
	game.trial_tapped.connect(_feedback.bind(false))
	if AudioServer.get_driver_name() == "Dummy": return
	for id: String in ["classic","deep","deep_alt","small"]:
		taps.append(load("res://assets/P0_audio/farts/fart_%s.mp3" % id) as AudioStream)
	for i: int in 8:
		voices.append(_player())
	for key: String in CUES:
		cues[key] = _samples(CUES[key],false)
	for frequencies: Array in [[98,147,196,247],[55,110,165],[82,246,410]]:
		var stem := _player()
		stem.stream = _samples(frequencies,true)
		stem.volume_db = -18.0
		stems.append(stem)
	game.completed.connect(_action)
	game.event_resolved.connect(_resolved)
	game.achievement_unlocked.connect(_unlocked)
	game.changed.connect(sync)
	sync()

func _player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	add_child(player)
	return player

func _samples(notes: Array, looped: bool) -> AudioStreamWAV:
	var count := RATE if looped else int(notes.size()*0.075*RATE)
	var data := PackedByteArray()
	data.resize(count*2)
	for i: int in count:
		var t := float(i)/RATE
		var value := 0.0
		if looped:
			for index: int in notes.size():
				value += sin(t*TAU*notes[index]) * (0.28/(1.0+index))
		else:
			var u := t/0.075
			var envelope := minf(1.0,fposmod(u,1.0)*12.0)*pow(1.0-fposmod(u,1.0),2)
			value = sin(t*TAU*notes[floori(u)])*envelope*0.36
		data.encode_s16(i*2,roundi(value*32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream

func sync() -> void:
	var fast: bool = game.economy.frenzy_until > game.now
	var active: bool = game.save.activeEvent != null
	if fast and not frenzy: _cue("frenzy")
	if active and not event: _cue("event")
	frenzy = fast
	event = active
	for i: int in stems.size():
		var on: bool = game.save.settings.music and (i == 0 or i == 1 and fast or i == 2 and active)
		if on and not stems[i].playing: stems[i].play()
		if not on and stems[i].playing: stems[i].stop()

func _sound(stream: AudioStream, pitch: float = 1.0) -> void:
	if not game.save.settings.sfx: return
	var player := voices[cursor]
	player.stream = stream
	player.pitch_scale = pitch
	player.play()
	cursor = (cursor+1)%voices.size()

func _tap(result: Dictionary) -> void:
	_feedback(result.crit)

func _feedback(critical: bool) -> void:
	if game.save.settings.haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(20 if critical else 8)
	if taps.is_empty(): return
	_sound(taps[variant],randf_range(0.94,1.06))
	variant = (variant+1)%taps.size()
	if critical: _cue("critical")

func _action(action: String, _id: String) -> void:
	match action:
		"buy","buy_auto","chest_buy": _cue("buy")
		"streak","flush": _cue(action)
		"chest_open","achievement","daily","daily_chest","bathroom","mission","offline","double_offline","dump_claim": _cue("bonus")

func _resolved(_event: String, success: bool, _gtp: int, _points: Big) -> void:
	_cue("win" if success else "loss")

func _unlocked(_id: String) -> void:
	_cue("achievement")

func _cue(key: String) -> void:
	_sound(cues[key])

func suspend(paused: bool) -> void:
	for player: AudioStreamPlayer in stems:
		player.stream_paused = paused
	for player: AudioStreamPlayer in voices:
		if paused: player.stop()
