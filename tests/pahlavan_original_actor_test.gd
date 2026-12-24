extends Node
## Structural/native actor and portrait contract for the original procedural rig.
## Headless verifies scene, input/animation linkage and lifecycle, not rendered pixels.
const PATH := "res://visual3d/pahlavan_original.tscn"
const FIGURE := preload(PATH)
var main: Node
var fails: Array[String] = []

func check(label: String, ok: bool, detail: Variant = "") -> void:
	print(("PASS " if ok else "FAIL ") + label + " " + str(detail))
	if not ok: fails.append(label)

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func physics(n: int) -> void:
	for i in n: await get_tree().physics_frame

func mesh_bounds(root: Node3D) -> AABB:
	var bounds := AABB()
	var first := true
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mesh := n as MeshInstance3D
		var mat := mesh.transform
		var parent := mesh.get_parent()
		while parent != root:
			mat = (parent as Node3D).transform * mat
			parent = parent.get_parent()
		var a := mat * mesh.get_aabb()
		bounds = a if first else bounds.merge(a)
		first = false
	return bounds

func run(m: Node) -> void:
	main = m
	await frames(5)
	var fig := FIGURE.instantiate() as Node3D
	check("fresh_authored_scene_no_external_dependencies", ResourceLoader.get_dependencies(PATH).is_empty() and not ResourceLoader.exists("res://visual3d/hero.scn"))
	var pivots: Dictionary = {"ArmR": Vector3(-0.31,1.44,0), "ArmL": Vector3(0.31,1.44,0), "LegR":Vector3(-0.15,0.89,0), "LegL":Vector3(0.15,0.89,0)}
	for limb: String in pivots:
		var joint := fig.get_node_or_null(limb) as Node3D
		check("exact_joint_interface_"+limb, joint != null and joint.position.is_equal_approx(pivots[limb]) and joint.get_child_count() == 1)
	var box := mesh_bounds(fig)
	check("feet_and_head_fit_existing_camera", box.position.y >= -0.02 and box.position.y <= 0.06 and box.end.y >= 1.99 and box.end.y <= 2.12 and box.size.x <= 1.18 and box.size.z <= 0.70, box)
	var all_native := true
	var meshes := fig.find_children("*", "MeshInstance3D", true, false)
	var surfaces := 0
	var vertices := 0
	var materials := {}
	var palette := {}
	for n in meshes:
		var mesh := (n as MeshInstance3D).mesh
		all_native = all_native and mesh is ArrayMesh and mesh.get_surface_count() == 1
		for i in mesh.get_surface_count():
			surfaces += 1
			var surface_data := mesh.surface_get_arrays(i)
			vertices += surface_data[Mesh.ARRAY_VERTEX].size()
			for tint: Color in surface_data[Mesh.ARRAY_COLOR]: palette[tint] = true
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			all_native = all_native and mat != null and mat.vertex_color_use_as_albedo and mat.albedo_texture == null
			materials[mat] = true
	check("baked_primitive_5_surface_budget_no_imported_texture", all_native and meshes.size() == 5 and surfaces == 5 and vertices == 1767 and materials.size() == 1 and palette.size() >= 8, [meshes.size(),surfaces,vertices,materials.size(),palette.size()])
	fig.free()
	var portrait: Texture2D = Game.pahlavan_portrait()
	var cached: Node = Game.portrait_studio
	check("portrait_cached_one_studio_and_texture", portrait != null and cached != null and Game.pahlavan_portrait() == portrait and Game.portrait_studio == cached and cached.vp.size == Vector2i(192,192))
	check("portrait_same_original_scene", cached.stage.get_node_or_null("PahlavanOriginal") != null and cached.stage.get_node("PahlavanOriginal").scene_file_path == PATH)
	Game.new_game("warrior")
	Game.Tut.skip()
	main.start_world()
	await frames(10)
	var hero: Node = main.player
	if not is_instance_valid(hero): get_tree().quit(1);return
	hero.invuln=9999
	main.goto_map("village",Vector2(540,575))
	await frames(10)
	var view: Node = hero.get_node_or_null("Pahlavan3D")
	check("native_warrior_uses_same_new_rig", is_instance_valid(view) and view.figure.scene_file_path == PATH and view.vp.size == Vector2i(128,128) and hero.anim.self_modulate.a == 0.0)
	if not is_instance_valid(view):get_tree().quit(1);return
	check("actual_sword_attached_to_right_hand_joint",view.weapon.get_parent() == view.arms[0] and view.arms[0].name == "ArmR" and view.weapon.position.is_equal_approx(Vector3(-0.16,-0.53,0.07)))
	var start: Vector2 = hero.global_position
	var moved_pose := false
	for i in 18:
		hero.joy=Vector2.RIGHT
		await physics(1)
		moved_pose = moved_pose or absf(view.legs[0].rotation.x) > 0.12
	hero.joy=Vector2.ZERO
	check("actual_walk_displacement_and_leg_animation", hero.global_position.distance_to(start)>4.0 and moved_pose,[start,hero.global_position])
	var attack_before: int = hero.swings
	hero.attack_press();hero.attack_release()
	var swung:=false
	for i in 40:
		await physics(1)
		swung = swung or (view.swing > 0.0 and absf(view.arms[0].rotation.x)>0.20)
	check("actual_attack_and_arm_arc",hero.swings>attack_before and swung,[attack_before,hero.swings])
	await physics(40)
	var roll_before: int = hero.rolls_n
	hero.joy = Vector2.LEFT
	hero.request_dodge()
	var rotating := false
	for i in 35:
		await physics(1)
		rotating = rotating or absf(view.figure.rotation.x) > 0.2
	hero.joy=Vector2.ZERO
	await physics(35)
	check("actual_dodge_roll_and_restoration",hero.rolls_n>roll_before and rotating and absf(view.figure.rotation.x)<0.001,[roll_before,hero.rolls_n])
	VisualPlaytest._dress(weakref(hero));VisualPlaytest._dress(weakref(hero))
	check("duplicate_dress_requests_do_not_allocate",hero.get_node("Pahlavan3D") == view and hero.find_children("Pahlavan3D","",true,false).size()==1)
	main.goto_map("forest",Vector2(740,95));await frames(10)
	check("map_transition_retains_real_warrior_overlay",main.player==hero and hero.get_node_or_null("Pahlavan3D")==view)
	var old_view: WeakRef = weakref(view)
	main._quit_to_title();await frames(10)
	check("return_to_title_frees_actor_overlay", old_view.get_ref()==null and Game.portrait_studio==cached)
	Game.new_game("mage");main.start_world();await frames(10)
	check("nonwarrior_controls_and_sprite_remain_unmodified",main.player!=null and main.player.get_node_or_null("Pahlavan3D")==null and main.player.anim.self_modulate.a==1.0)
	print("PAHLAVAN_ORIGINAL_JSON "+JSON.stringify({"fails":fails}))
	get_tree().quit(0 if fails.is_empty() else 1)
