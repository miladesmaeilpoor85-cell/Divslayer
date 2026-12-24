extends Node
## Source/resource/material contract checks for original project shader
## rewrites. Headless rendering cannot certify GPU pixels or compilation.
var failures:=0
var count:=0
var main:Node
func check(label:String,ok:bool)->void:
	count+=1
	failures+=int(not ok)
	print(("PASS " if ok else "FAIL ")+label)

func frames(n:int)->void:
	for i in n:await get_tree().physics_frame

func run(m:Node)->void:
	main=m
	var expected={
		"res://scripts/fx/hero_look.gdshader":{"mask_tex":TYPE_OBJECT,"mid":TYPE_VECTOR3,"dark":TYPE_VECTOR3,"light":TYPE_VECTOR3,"key":TYPE_FLOAT,"amount":TYPE_FLOAT},
		"res://scripts/fx/terrain.gdshader":{"splat":TYPE_OBJECT,"tex_base":TYPE_OBJECT,"tex_r":TYPE_OBJECT,"tex_g":TYPE_OBJECT,"tex_b":TYPE_OBJECT,"noise":TYPE_OBJECT,"map_size":TYPE_VECTOR2,"units":TYPE_VECTOR4,"use":TYPE_VECTOR3,"edges":TYPE_VECTOR3,"rough":TYPE_FLOAT,"macro":TYPE_FLOAT,"tint":TYPE_VECTOR3,"sat":TYPE_FLOAT,"gains":TYPE_VECTOR4,"cheap":TYPE_BOOL},
		"res://shaders/alborz_wind_parallax.gdshader":{"wind_dir":TYPE_VECTOR2,"wind_speed":TYPE_FLOAT,"wind_alpha":TYPE_FLOAT,"streak_color":TYPE_COLOR,"streak_density":TYPE_FLOAT},
		"res://shaders/divslayer_combat_sprite.gdshader":{"outline_enabled":TYPE_BOOL,"eight_way":TYPE_BOOL,"outline_width":TYPE_FLOAT,"outline_color":TYPE_COLOR,"flash_amount":TYPE_FLOAT,"flash_color":TYPE_COLOR,"rage_amount":TYPE_FLOAT,"rage_color":TYPE_COLOR,"rage_pulse_speed":TYPE_FLOAT},
		"res://shaders/divslayer_dissolve_ember.gdshader":{"noise_tex":TYPE_OBJECT,"progress":TYPE_FLOAT,"edge_width":TYPE_FLOAT,"edge_color":TYPE_COLOR},
		"res://shaders/divslayer_foliage_wind.gdshader":{"wind_strength":TYPE_FLOAT,"wind_speed":TYPE_FLOAT,"phase_offset":TYPE_FLOAT}
	}
	for path:String in expected:
		var s:=load(path) as Shader
		check("resource_"+path,s!=null and s.resource_path==path and "shader_type canvas_item" in s.code)
		if s==null:continue
		var reflected:Dictionary={}
		for u in s.get_shader_uniform_list():
			var n:=str(u.get("name",""))
			if not n.is_empty():reflected[n]=int(u["type"])
		# Dummy rendering may omit reflection. Validate explicit source
		# declarations and storage in the actual ShaderMaterial instead.
		var mat:=ShaderMaterial.new()
		mat.shader=s
		var names:Dictionary=expected[path]
		var declarations:=true
		var storage:=true
		var re:=RegEx.new()
		re.compile("uniform\\s+\\w+\\s+(\\w+)")
		var found:Array[String]=[]
		for result in re.search_all(s.code):found.append(result.get_string(1))
		for name:String in names:
			declarations=declarations and found.has(name)
			var value:Variant
			match int(names[name]):
				TYPE_OBJECT:
					var img:=Image.create(2,2,false,Image.FORMAT_RGBA8)
					img.fill(Color.WHITE)
					value=ImageTexture.create_from_image(img)
				TYPE_VECTOR2:value=Vector2(1.0,2.0)
				TYPE_VECTOR3:value=Vector3(0.2,0.3,0.4)
				TYPE_VECTOR4:value=Vector4(1,2,3,4)
				TYPE_FLOAT:value=0.25
				TYPE_BOOL:value=true
				TYPE_COLOR:value=Color(0.7,0.5,0.3,0.9)
			mat.set_shader_parameter(name,value)
			storage=storage and mat.get_shader_parameter(name)==value
		check("exact_uniform_names_"+path,declarations and found.size()==names.size())
		check("actual_material_storage_"+path,storage)
		if not reflected.is_empty():
			var ok:=reflected.size()==names.size()
			for name:String in names:ok=ok and reflected.get(name,-1)==names[name]
			check("native_shader_reflection_"+path,ok)
		else:
			print("LIMITATION dummy renderer supplied no uniform reflection for ",path)
	Game.new_game("warrior")
	Game.Tut.skip()
	Game.set_setting("sound",false)
	Game.set_setting("music",false)
	Game.set_setting("fx",1)
	main.start_world()
	await frames(9)
	var look:=Game.Looks.material("warrior_starter","crimson") as ShaderMaterial
	check("real_hero_mask_and_palette",look!=null and look.shader.resource_path=="res://scripts/fx/hero_look.gdshader" and look.get_shader_parameter("mask_tex")!=null and float(look.get_shader_parameter("key"))>0.0)
	for quality in [1,0]:
		Game.set_setting("fx",quality)
		main.goto_map("camp",Vector2(450,500))
		await frames(12)
		var terrain:Node=main.world.get_node_or_null("Terrain")
		var mat:ShaderMaterial=terrain.material if is_instance_valid(terrain) else null
		check("real_camp_terrain_quality_"+str(quality),mat!=null and mat.shader.resource_path=="res://scripts/fx/terrain.gdshader" and bool(mat.get_shader_parameter("cheap"))==(quality==0) and mat.get_shader_parameter("map_size")==main.world.size and mat.get_shader_parameter("splat")!=null)
		check("existing_cover_atlas_"+str(quality),is_instance_valid(terrain) and terrain.find_children("CoverPatch_*","Sprite2D",false,false).size()==9)
	print("ORIGINAL_SHADER_CONTRACT checks=",count," failures=",failures," renderer=",DisplayServer.get_name())
	get_tree().quit(0 if failures==0 else 1)
