extends SceneTree
## Offline authored-native primitive geometry merger. No old hero mesh used.
## One vertex-colored ArrayMesh surface per articulated body part.
const SOURCE := "res://art_source/pahlavan_original/pahlavan_primitives.tscn"
const OUTPUT := "res://visual3d/pahlavan_original.tscn"

func _initialize() -> void:
	var source_scene := load(SOURCE) as PackedScene
	if source_scene == null:quit(1);return
	var source := source_scene.instantiate() as Node3D
	var output := Node3D.new()
	output.name = "PahlavanOriginal"
	var painted := StandardMaterial3D.new()
	painted.resource_name = "Pahlavan vertex paint"
	painted.vertex_color_use_as_albedo = true
	painted.albedo_color = Color.WHITE
	painted.roughness = 0.72
	painted.metallic = 0.10
	var counts := {}
	for limb: Node3D in source.get_children():
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		for part: MeshInstance3D in limb.get_children():
			var primitive := part.mesh as PrimitiveMesh
			if primitive == null or primitive.get_surface_count() != 1: quit(2);return
			var mat := primitive.material as StandardMaterial3D
			if mat == null or mat.albedo_texture != null:quit(3);return
			var arrays := primitive.surface_get_arrays(0)
			var pverts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var pi: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var offset := verts.size()
			var normal_basis := part.transform.basis.inverse().transposed()
			for i in pverts.size():
				verts.append(part.transform * pverts[i])
				normals.append((normal_basis * pn[i]).normalized())
				colors.append(mat.albedo_color)
			if pi.is_empty():
				for i in pverts.size():indices.append(offset + i)
			else:
				for i in pi:indices.append(offset + i)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.resource_name = "Original " + str(limb.name)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, painted)
		var joint := Node3D.new()
		joint.name = limb.name
		joint.transform = limb.transform
		output.add_child(joint)
		joint.owner = output
		var geom := MeshInstance3D.new()
		geom.name = "BakedGeometry"
		geom.mesh = mesh
		joint.add_child(geom)
		geom.owner = output
		counts[str(limb.name)] = {"vertices":verts.size(),"triangles":indices.size()/3}
	var scene := PackedScene.new()
	var packed_result := scene.pack(output)
	if packed_result != OK:quit(4);return
	var save_result := ResourceSaver.save(scene, OUTPUT)
	print("BAKE_PALAVAN ",JSON.stringify(counts)," result=",save_result)
	source.free();output.free();quit(save_result)
