extends "res://scripts/arena_obj.gd"
## Dormant, real attackable nursery egg. No membership in the boss's
## arena group and no inherited cap; actual hatch delegates one child.
var nursery:Node
var site: String
var slot: int
var active:=false

func _physics_process(dt:float)->void:
	if not active:return
	super._physics_process(dt)

func hurt(amount:float,crit:bool,from_dir:Vector2,heavy:=false)->void:
	if not dead and is_instance_valid(nursery):nursery.activate_site(site)
	super.hurt(amount,crit,from_dir,heavy)

func apply_status(kind:String,sec:float,potency:=1.0)->void:
	if not dead and is_instance_valid(nursery):nursery.activate_site(site)
	super.apply_status(kind,sec,potency)

func _hatch()->void:
	if dead:return
	if not is_instance_valid(nursery):return
	nursery.hatch_child(site,slot,self)
	vanish()

func die()->void:
	if dead:return
	if is_instance_valid(nursery):nursery.egg_destroyed(site,slot,self)
	super.die()
