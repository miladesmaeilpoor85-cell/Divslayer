extends "res://tests/questpointtest.gd"
## Focused scheduling and backup regression; actual combat input/relaunch
## is independently covered in a normal --playtest run.
func snap() -> Array:
	return [FileAccess.get_file_as_string(Game.SAVE_PATH), FileAccess.get_file_as_string(Game.SAVE_PATH+".bak")]

func flush() -> void:
	await frames(61)

func run(m: Node) -> void:
	main=m
	Game.new_game("paladin")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	var w: Node=main.world
	var p: Node=main.player
	Game.state["gold"]=100
	Game.hp=20
	Game.save_game()
	var before:=snap()
	var pose:=Vector2(float(Game.state.x),float(Game.state.y))
	# Distinct primary and backup, two ordinary rewards in one short burst.
	Game.state["gold"]=105
	Game.queue_ordinary_reward_checkpoint(w)
	var generation:int=Game._ordinary_reward_save_generation
	Game.state["gold"]=110
	Game.queue_ordinary_reward_checkpoint(w)
	check("coalesced_no_immediate_write", snap()==before and Game._ordinary_reward_save_generation==generation and Game._ordinary_reward_save_pending)
	await flush()
	var now:=snap()
	var read:Dictionary=Game.read_game_save(Game.SAVE_PATH)
	check("one_living_reward_checkpoint_and_backup", int(read.state.gold)==110 and float(read.hp)>0.0 and now[1]==before[0] and not Game._ordinary_reward_save_pending)
	check("preserve_checkpoint_position", Vector2(float(read.state.x),float(read.state.y))==pose)
	await flush()
	check("no_periodic_writes", snap()==now)
	# Existing explicit save wins, pending callback cannot rotate again.
	Game.state["gold"]=115
	Game.queue_ordinary_reward_checkpoint(w)
	Game.save_game()
	now=snap()
	await flush()
	check("explicit_save_cancels_pending", snap()==now and not Game._ordinary_reward_save_pending)
	# A reward followed by death must not replace the two living generations.
	Game.state["gold"]=120
	Game.queue_ordinary_reward_checkpoint(w)
	Game.hp=0.0
	p.dead=true
	await flush()
	check("dead_pending_preserves_primary_backup",snap()==now and not Game._ordinary_reward_save_pending)
	Game.queue_ordinary_reward_checkpoint(w)
	check("dead_cannot_queue",not Game._ordinary_reward_save_pending)
	p.dead=false
	Game.hp=20
	Game.queue_ordinary_reward_checkpoint(w)
	Game.fight={"map":"village","type":"boss"}
	await flush()
	check("boss_engagement_pending_guard",snap()==now and not Game._ordinary_reward_save_pending)
	Game.queue_ordinary_reward_checkpoint(w)
	check("engaged_boss_cannot_queue",not Game._ordinary_reward_save_pending)
	Game.fight={}
	# Rehearsal at queue and flush (virtual save_game guard retained).
	Game.rehearsal=true
	Game.practice_stage="ForestQuickStart"
	Game.queue_ordinary_reward_checkpoint(w)
	check("rehearsal_cannot_queue",not Game._ordinary_reward_save_pending)
	Game.rehearsal=false
	Game.queue_ordinary_reward_checkpoint(w)
	check("practice_stage_cannot_queue",not Game._ordinary_reward_save_pending)
	Game.practice_stage=""
	Game.queue_ordinary_reward_checkpoint(w)
	Game.rehearsal=true
	await flush()
	check("rehearsal_pending_guard",snap()==now and not Game._ordinary_reward_save_pending)
	Game.rehearsal=false
	# Special modes: direct synchronous flag probes don't construct fake arenas.
	Game.rush={"active":true}
	Game.queue_ordinary_reward_checkpoint(w)
	check("rush_cannot_queue",not Game._ordinary_reward_save_pending)
	Game.rush={}
	w.rush=true
	Game.queue_ordinary_reward_checkpoint(w)
	check("rush_world_cannot_queue",not Game._ordinary_reward_save_pending)
	w.rush=false
	var key:String=w.key
	w.key="trial"
	Game.queue_ordinary_reward_checkpoint(w)
	check("trial_key_cannot_queue",not Game._ordinary_reward_save_pending)
	w.key=key
	# Replaced hero generation must be immune to stale timer callback.
	Game.queue_ordinary_reward_checkpoint(w)
	Game.new_game("mage")
	Game.save_game()
	now=snap()
	await flush()
	check("new_hero_no_old_pending_write",snap()==now and Game.cls=="mage" and not Game._ordinary_reward_save_pending)
	# This is a new living hero, save on current ordinary world then load.
	Game.queue_ordinary_reward_checkpoint(w)
	check("new_hero_can_queue",Game._ordinary_reward_save_pending)
	Game.load_game()
	now=snap()
	await flush()
	check("reload_cancels_pending",snap()==now and not Game._ordinary_reward_save_pending)
	print("ORDINARY_REWARD_FOCUSED ",JSON.stringify(results))
	get_tree().quit(0 if fails.is_empty() else 1)
