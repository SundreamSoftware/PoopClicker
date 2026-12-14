extends SceneTree
## Exercise the same mix graph in CI on Godot's dummy audio driver.
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(value: bool, test: String) -> void:
	checks += 1
	if not value:
		printerr("FAIL audio: ", test)
		failures += 1

func _streams(audio: GameAudio) -> void:
	for i: int in audio.stems.size():
		var track := audio.stems[i].stream as AudioStreamOggVorbis
		_check(track.loop and track.bpm == [80, 72][i], "loop settings %d" % i)
		var playback := track.instantiate_playback()
		playback.start(track.get_length() - 0.02)
		playback.mix_audio(1.0, 4096)
		_check(playback.get_loop_count() == 1, "decoded loop boundary %d" % i)
		playback.stop()
	for i: int in audio.taps.size():
		var tap := audio.taps[i].instantiate_playback()
		tap.start(GameAudio.TAP_OFFSETS[i])
		var frames := tap.mix_audio(1.0, roundi(AudioServer.get_mix_rate() * 0.010))
		var peak := 0.0
		for sample: Vector2 in frames: peak = maxf(peak, sample.abs().x)
		_check(peak * db_to_linear(GameAudio.TAP_DB) > 0.001, "attack within 10 ms %d" % i)
		tap.stop()

func _controls(page: OptionsPage, audio: GameAudio) -> void:
	var game := page.game
	var slider := page.find_child("AudioSfxVolume", true, false) as HSlider
	_check(slider != null and slider.editable, "SFX slider")
	if not slider: return
	slider.drag_started.emit()
	var revision: int = game.save.saveRevision
	slider.value = 25
	slider.value = 45
	_check(game.save.saveRevision == revision, "no autosave per motion")
	slider.drag_ended.emit(true)
	_check(game.save.settings.sfxVolume == 45 and game.save.saveRevision == revision + 1, "one slider commit")
	(page.find_child("AudioMusicVolume", true, false) as HSlider).value = 30
	_check(game.save.settings.musicVolume == 30, "music level")
	var count: int = game.save.tapCount
	(page.find_child("AudioPreview", true, false) as Button).pressed.emit()
	_check(audio._cue_player.playing and game.save.tapCount == count, "preview without gameplay")
	(page.find_child("AudioTrack1", true, false) as Button).pressed.emit()
	_check(game.save.settings.musicTrack == 1 and audio.stems[1].playing, "track selector")
	(page.find_child("AudioSfx", true, false) as Button).pressed.emit()
	_check(not audio._cue_player.playing and audio.stems[1].playing, "mute in-flight SFX independently")
	_check((page.find_child("AudioPreview", true, false) as Button).disabled, "mute disables preview")
	(page.find_child("AudioSfx", true, false) as Button).pressed.emit()

func _commands(game: GameSession, audio: GameAudio) -> void:
	for pair: Array in [["buy", "plunger_intern", "buy"], ["buy", "more_fiber", "upgrade"],
			["buy_skin", "coffee_poop", "skin"], ["chest_buy", "", "chest"]]:
		audio._action(pair[0], pair[1])
		_check(audio._cue_player.stream == audio.cues[pair[2]], "cue %s" % pair[2])
	for tier: String in GameAudio.REWARDS:
		audio._action("flush" if tier == "flush" else "chest_open", tier)
		var stream := audio._cue_player.stream
		_check(stream == GameAudio.REWARDS[tier] and stream.get_length() >= 3.19, "reward " + tier)
		audio.skip_reward()
		_check(audio._reward_active and audio._cue_player.playing, "skip keeps result " + tier)
		audio.end_reward()
		_check(not audio._reward_active and not audio._cue_player.playing, "close " + tier)
	audio._unlocked("first")
	audio._unlocked("second")
	audio._resolved("golden_poop", true, 1, Big.of(0))
	audio._try_achievement()
	_check(audio._cue_player.stream == audio.cues.win and audio._achievement_pending, "result before unlocks")
	audio._cue_player.stop()
	audio._after_cue()
	_check(audio._cue_player.stream == audio.cues.achievement and not audio._achievement_pending, "one unlock cue")
	for i: int in 24: audio._feedback(false)
	_check(audio.voices.size() == 6 and audio._cue_player.playing, "bounded taps preserve cue")
	game.act("setting", "sfx", 0)
	_check(not audio.voices.any(func(p: AudioStreamPlayer) -> bool: return p.playing), "stop all taps")

func _saved(game: GameSession, path: String) -> void:
	var saved := SaveStore.new(path).restore(game.now)
	_check(not saved.settings.sfx and saved.settings.music and saved.settings.musicTrack == 1
		and saved.settings.sfxVolume == 45 and saved.settings.musicVolume == 30, "persist mix")
	for key: String in ["sfxVolume", "musicVolume", "musicTrack"]: saved.settings.erase(key)
	var migrated := SaveMigration.decode(saved, game.now)
	_check(not migrated.settings.sfx and migrated.settings.musicTrack == 0
		and migrated.settings.sfxVolume == 100 and migrated.settings.musicVolume == 100, "legacy mix")
	saved.settings.merge({"musicVolume": 999, "sfxVolume": -10, "musicTrack": 10})
	migrated = SaveMigration.decode(saved, game.now)
	_check(migrated.settings.musicVolume == 100 and migrated.settings.sfxVolume == 0
		and migrated.settings.musicTrack == 1, "bound imported settings")

func _run() -> void:
	var initial := AudioServer.bus_count
	var path := "user://audio-test-%d.json" % Time.get_ticks_usec()
	var app := (load("res://main/main.tscn") as PackedScene).instantiate() as GameRoot
	app.storage_path = path
	root.add_child(app)
	app.clock.stop()
	app.dialogs._ack("skip")
	var audio := app.sound
	if audio.stems.is_empty(): audio._setup_mix()
	var effect := AudioServer.get_bus_effect(AudioServer.get_bus_index(audio._mix_bus), 0) as AudioEffectHardLimiter
	_check(effect and effect.ceiling_db <= -3, "headroom on shared bus")
	_streams(audio)
	app.navigate("settings")
	_controls(app.panels.page as OptionsPage, audio)
	_commands(app.game, audio)
	_saved(app.game, path)
	await create_timer(0.35).timeout
	_check(not audio.stems[0].playing and audio.stems[1].playing, "outgoing stem stopped")
	app.game.act("setting", "music", 0)
	await create_timer(0.2).timeout
	app.queue_free()
	await process_frame
	_check(AudioServer.bus_count == initial, "bus cleanup")
	for suffix: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("Audio checks ", checks, ", failures ", failures)
	quit(1 if failures else 0)
