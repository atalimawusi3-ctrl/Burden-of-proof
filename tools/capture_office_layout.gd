extends SceneTree
## Renders the story office from above and from the door, with markers for where the story puts people.
func _init() -> void:
	root.size = Vector2i(1000, 700)
	var office: Node3D = load("res://scripts/world/law_office.gd").new()
	root.add_child(office)
	var marks := {"elias_now": Vector3(-0.9, 0, -1.6), "arthur_now": Vector3(1.4, 0, 1.6)}
	for k in marks:
		var m := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.18; c.bottom_radius = 0.18; c.height = 1.7
		m.mesh = c
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1, 0.2, 0.2) if k.begins_with("elias") else Color(0.2, 0.6, 1)
		m.material_override = mat
		m.position = marks[k] + Vector3(0, 0.85, 0)
		office.add_child(m)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	await process_frame
	for mi in office.find_children("*", "MeshInstance3D", true, false):
		var n := mi as MeshInstance3D
		if n.mesh != null and (n.global_position.y + n.get_aabb().position.y * 0.0) > 2.9:
			n.visible = false
	cam.global_position = office.to_global(Vector3(0, 7.5, 0.01))
	cam.look_at(office.to_global(Vector3(0, 0, 0)), Vector3(0, 0, -1))
	cam.fov = 50
	for i in 20: await process_frame
	root.get_texture().get_image().save_png("/tmp/office_top.png")
	cam.global_position = office.to_global(Vector3(3.4, 2.2, 2.6))
	cam.look_at(office.to_global(Vector3(0, 0.9, -0.8)))
	cam.fov = 70
	for i in 20: await process_frame
	root.get_texture().get_image().save_png("/tmp/office_door.png")
	quit()
