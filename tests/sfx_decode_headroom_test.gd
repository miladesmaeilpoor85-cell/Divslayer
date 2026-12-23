extends Node
## Native recorded-voice gain contract; no device audio assertion.
var failures:=0
func check(label:String,ok:bool)->void:
	print(("PASS " if ok else "FAIL ")+label)
	failures+=int(not ok)

func _reset_voices()->void:
	for p in Sfx.players:p.stop()
	Sfx.step_player.stop()
	Sfx._last_t.clear()

func _recorded(name:String,expected:float)->bool:
	_reset_voices()
	Sfx.play(name,0.0,0.0)
	for p in Sfx.players:
		if p.playing and Sfx.files.get(name,[]).has(p.stream):
			return is_equal_approx(p.volume_db,expected)
	return false

func run(_main:Node)->void:
	Game.set_setting("sound",true)
	Game.set_setting("music",false)
	Game.set_setting("svol",1)
	for name in ["hurt","hit","bug","achieve","defeat"]:
		check("measured_headroom_"+name,_recorded(name,float(Sfx.GAIN[name])-float(Sfx.DECODE_HEADROOM_DB[name])))
	# The correction is not a global SFX bus change and does not touch
	# other ordinary/boss cue gains or the procedural heartbeat.
	check("only_five_measured_categories",Sfx.DECODE_HEADROOM_DB.size()==5)
	for name in ["roar","clank","swing","crit","trap"]:
		check("unchanged_cue_"+name,_recorded(name,float(Sfx.GAIN[name])))
	_reset_voices()
	Sfx.play("heart",-3.0,0.0)
	var heart_ok:=false
	for p in Sfx.players:
		if p.playing and p.stream==Sfx.streams["heart"]:heart_ok=is_equal_approx(p.volume_db,-3.0)
	check("unchanged_synth_heartbeat",heart_ok)
	_reset_voices()
	Game.set_setting("sound",false)
	Sfx.play("hurt",0.0,0.0)
	check("sound_off_allows_no_new_hurt",Sfx.players.all(func(p):return not p.playing))
	Game.set_setting("sound",true)
	var bus:=AudioServer.get_bus_index("SFX")
	for setting in 3:
		Game.set_setting("svol",setting)
		check("bus_setting_unchanged_"+str(setting),is_equal_approx(AudioServer.get_bus_volume_db(bus),float(Sfx.LEVEL_DB[setting])))
	_reset_voices()
	get_tree().quit(0 if failures==0 else 1)
