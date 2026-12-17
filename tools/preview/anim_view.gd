# Renders animations on the player model for a quick look (run through tools/test/run.py preview).
# Not part of the game.
extends SceneTree
var shots: Array = []
func _initialize() -> void:
	var vp := SubViewport.new(); vp.size = Vector2i(500, 500); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp)
	var w: Node = vp
	var holder := Node3D.new(); w.add_child(holder)
	var player := (load("res://src/gameplay/player/player.tscn") as PackedScene).instantiate()
	var model: Node3D = player.get_node("Root")
	player.remove_child(model); model.owner = null
	holder.add_child(model)
	for c in model.find_children("*", "SkeletonModifier3D", true, false): c.active = false
	var ap := AnimationPlayer.new(); holder.add_child(ap); ap.root_node = ap.get_path_to(holder)
	var dir := "res://assets/animations/entities/player/"
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() in ["fbx", "glb"]:
			var lib: Resource = load(dir + f)
			if lib is AnimationLibrary:
				ap.add_animation_library(f.get_basename(), lib)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(8, 8); ground.mesh = pm; w.add_child(ground)
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.35,0.45,0.35); ground.material_override = mat
	var marker := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.1, 0.02, 1.0); marker.mesh = bm; marker.position = Vector3(0, 0.01, 0.5); w.add_child(marker)
	var mm := StandardMaterial3D.new(); mm.albedo_color = Color(1,0.2,0.2); marker.material_override = mm
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); w.add_child(sun)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.6,0.7,0.85); env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.6; w.add_child(env)
	var cam := Camera3D.new(); w.add_child(cam)
	var view := OS.get_environment("VIEW")
	await process_frame
	var cp := Vector3(4.6, 1.6, 0)
	var ct := Vector3(0, 1.0, 0)
	if view == "front": cp = Vector3(0.5, 5.0, 0.01); ct = Vector3(0, 0, 0)
	if view == "top": cp = Vector3(0.01, 9, 0); ct = Vector3.ZERO
	cam.look_at_from_position(cp, ct)
	cam.current = true
	await process_frame
	print("CAM ", cam.global_transform, " in_tree ", cam.is_inside_tree(), " vp ", cam.get_viewport())
	var list := OS.get_environment("ANIMS").split(",", false)
	if list.is_empty():
		for a in ap.get_animation_list(): list.append(a)
	var out := OS.get_environment("T_OUT") if OS.get_environment("T_OUT") != "" else "."
	print("ANIMS ", list)
	for a in list:
		var an := ap.get_animation(a)
		for part in [0.0, 0.33, 0.66, 1.0]:
			ap.play(a); ap.seek(an.length * part * 0.999, true); ap.pause()
			await process_frame; await process_frame; await process_frame
			var img := vp.get_texture().get_image()
			img.save_png("%s/%s_%d.png" % [out, a.replace("/", "-"), int(part*100)])
	quit()
