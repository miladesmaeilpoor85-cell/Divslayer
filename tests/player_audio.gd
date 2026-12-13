extends Node
## Staged 9-second in-engine mixer probe. Requires a disposable user profile.
## Run with a realtime audio driver (Dummy is fine), without --fixed-fps.
var caps := {}
var rate := 0
func collect(seconds: float) -> void:
	var target := int(rate * seconds)
	while caps.Master.get_frames_available() < target:
		await get_tree().process_frame

func run(main: Node) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if Game.has_save():
		get_tree().quit(2)
		return
	Game.new_game("warrior")
	Game.set_lang("fa")
	Game.Tut.skip()
	Game.set_setting("sound",true)
	Game.set_setting("music",true)
	main.start_world()
	await get_tree().create_timer(2.2).timeout
	rate = int(AudioServer.get_mix_rate())
	print("audio ", AudioServer.get_driver_name(), " rate ",rate," track ",Music.playing, " map ",main.world.key)
	for bus in ["Master", "SFX", "Music"]:
		var cap := AudioEffectCapture.new()
		cap.buffer_length=14.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus),cap)
		caps[bus]=cap
	await collect(2.5)
	var zal:Node
	for n in get_tree().get_nodes_in_group("npcs"):
		if n.get_meta("id","")=="elder":
			zal=n
			break
	print("ZAL ",zal)
	main._on_interact(zal)
	print("DIALOG ",main.hud.dialogue.visible," pages ",main.hud.dialogue.lines.size())
	await collect(3.6)
	main.hud.dialogue.skip_typing()
	main.hud.dialogue.advance()
	await collect(4.8)
	for i in 12:
		if not main.hud.dialogue.visible:break
		main.hud.dialogue.skip_typing()
		main.hud.dialogue.advance()
		await get_tree().create_timer(0.20).timeout
	print("Dialogue ended ",not main.hud.dialogue.visible, " paused ", get_tree().paused)
	await collect(6.0)
	var foe:Node = main.world.spawn_enemy("imp",main.player.global_position+Vector2(24,0))
	print("ENEMY ",foe.hp," START ",caps.Master.get_frames_available())
	main.player.attack()
	await collect(6.65)
	print("HP after ",foe.hp if is_instance_valid(foe) else "gone")
	main.player.attack(true)
	await collect(7.5)
	main.player.attack()
	await collect(9.3)  # Allow for bus effects starting on adjacent mix blocks.
	for bus in caps:
		var cap:AudioEffectCapture=caps[bus]
		var count:=cap.get_frames_available()
		print(bus," frames ",count," lost ",cap.get_discarded_frames())
		if cap.get_discarded_frames() or count < rate * 9:
			get_tree().quit(3)
			return
	var frames: PackedVector2Array = caps.Master.get_buffer(rate * 9)
	var pcm := PackedByteArray()
	pcm.resize(frames.size() * 4)
	var peak := 0.0
	for i in frames.size():
		var pair := frames[i]
		peak = maxf(peak, maxf(absf(pair.x), absf(pair.y)))
		pcm.encode_s16(i*4, roundi(clampf(pair.x,-1,1)*32767))
		pcm.encode_s16(i*4+2, roundi(clampf(pair.y,-1,1)*32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = rate
	wav.data = pcm
	print("Master sample peak dBFS ", linear_to_db(peak))
	var result := wav.save_to_wav("user://player-mix.wav")
	get_tree().quit(0 if result == OK and peak > 0.001 else 1)
