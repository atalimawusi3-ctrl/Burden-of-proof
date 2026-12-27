extends SceneTree
## Prints root-motion and scale info for the lawyer animations:
##   godot --headless --path . --script res://tools/anim_check.gd


func _initialize() -> void:
	for path in ["res://assets/characters/lawyer/walking.fbx", "res://assets/characters/lawyer/idle.fbx"]:
		print("=== ", path)
		var node: Node = (load(path) as PackedScene).instantiate()
		var player: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
		for anim_name in player.get_animation_list():
			var anim: Animation = player.get_animation(anim_name)
			var hips := anim.find_track(NodePath("Skeleton3D:mixamorig7_Hips"), Animation.TYPE_POSITION_3D)
			if hips >= 0:
				var count := anim.track_get_key_count(hips)
				print("  '%s' hips position keys=%d first=%s last=%s" % [anim_name, count, anim.track_get_key_value(hips, 0), anim.track_get_key_value(hips, count - 1)])
		var skeleton: Skeleton3D = node.find_children("*", "Skeleton3D", true, false)[0]
		print("  skeleton scale=", skeleton.scale, " node scale=", node.scale, " rot=", node.rotation_degrees)
		for mesh_node in node.find_children("Ch33_Body", "MeshInstance3D", true, false):
			print("  body aabb=", mesh_node.get_aabb(), " mesh_node.scale=", mesh_node.scale)
		node.free()
	quit(0)
