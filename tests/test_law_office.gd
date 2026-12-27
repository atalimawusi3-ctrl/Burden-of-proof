extends "res://tests/test_case.gd"
## The law office interior: what is in the room, and that the physics works.

const OfficeScript := preload("res://scripts/world/law_office.gd")
const PlayerScript := preload("res://scripts/player/player.gd")
const GameInputScript := preload("res://scripts/input/game_input.gd")

const ORIGIN := Vector3(400.0, 0.0, 400.0)


func _make_office() -> Node3D:
	var office: Node3D = OfficeScript.new()
	office.position = ORIGIN
	tree.root.add_child(office)
	return office


func _count_nodes(node: Node) -> int:
	var n := 1
	for child in node.get_children():
		n += _count_nodes(child)
	return n


func _make_player(game_input: Node, global_pos: Vector3) -> CharacterBody3D:
	var player: CharacterBody3D = PlayerScript.new()
	player.input = game_input
	player.show_model = false
	player.position = global_pos
	tree.root.add_child(player)
	return player


func test_the_room_has_what_a_lawyers_office_should() -> void:
	var office := _make_office()
	for node_name in ["Desk", "CaseBook", "Bookcase", "LawBook", "Door", "Rug", "Radiator", "Cabinet", "Coat", "Typewriter", "Nameplate"]:
		check(office.find_child(node_name, true, false) != null, "office has %s" % node_name)
	var shelf_books: MultiMeshInstance3D = office.find_child("ShelfBooks", true, false)
	check(shelf_books != null and shelf_books.multimesh.instance_count > 40, "the bookcase is full of books")
	var lights := 0
	for child in office.get_children():
		if child is OmniLight3D:
			lights += 1
	check(lights == 4, "four lights keep it cheap for phones (got %d)" % lights)
	check(_count_nodes(office) < 400, "the room stays small (%d nodes)" % _count_nodes(office))
	office.free()


func test_every_hotspot_exists_and_sits_inside_the_room() -> void:
	var office := _make_office()
	check(office.hotspot_ids().size() == 3, "door, desk and shelf")
	for hotspot_id in office.hotspot_ids():
		check(office.get_node_or_null("Hotspot_" + hotspot_id) != null, "hotspot node for %s" % hotspot_id)
		var p: Vector3 = OfficeScript.HOTSPOTS[hotspot_id]
		check(absf(p.x) < OfficeScript.ROOM_HALF_X and absf(p.z) < OfficeScript.ROOM_HALF_Z, "%s is inside the room" % hotspot_id)
	office.free()


func test_the_spawn_point_is_inside_the_room_and_clear_of_every_hotspot() -> void:
	var office := _make_office()
	var spawn: Vector3 = office.to_local(office.spawn_position())
	check(absf(spawn.x) < 4.0 and absf(spawn.z) < 3.0, "spawn is inside the room")
	for hotspot_id in office.hotspot_ids():
		var p: Vector3 = OfficeScript.HOTSPOTS[hotspot_id]
		var flat := Vector2(spawn.x - p.x, spawn.z - p.z).length()
		check(flat > OfficeScript.HOTSPOT_RADIUS + 0.4, "spawn does not start inside %s (distance %.2f)" % [hotspot_id, flat])
	office.free()


func test_books_can_be_hidden_while_they_are_in_the_readers_hands() -> void:
	var office := _make_office()
	office.set_book_visible("case", false)
	check(not (office.get_node("CaseBook") as Node3D).visible, "case book leaves the desk")
	check((office.get_node("LawBook") as Node3D).visible, "the law book is untouched")
	office.set_book_visible("law", false)
	office.set_book_visible("case", true)
	office.set_book_visible("law", true)
	check((office.get_node("CaseBook") as Node3D).visible and (office.get_node("LawBook") as Node3D).visible, "both back in place")
	office.free()


func test_the_player_stands_on_the_floor_and_the_desk_blocks_the_way() -> void:
	var office := _make_office()
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	tree.root.add_child(game_input)
	var player := _make_player(game_input, office.spawn_position())
	for i in range(10):
		await tree.physics_frame
	check(player.position.y > -0.05 and player.position.y < 0.2, "player stands on the floor (y=%.2f)" % player.position.y)
	game_input.touch_move = Vector2(0.0, -1.0)   # walk north, straight at the desk
	for i in range(160):
		await tree.physics_frame
	var local := office.to_local(player.position)
	check(local.z > -0.6, "the desk stops the player (z=%.2f)" % local.z)
	check(absf(local.x) < 4.0 and local.z < 3.0, "still inside the room")
	player.free()
	game_input.free()
	office.free()


func test_the_walls_keep_the_player_in() -> void:
	var office := _make_office()
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	tree.root.add_child(game_input)
	var player := _make_player(game_input, office.to_global(Vector3(2.0, 0.05, 0.0)))
	game_input.touch_move = Vector2(1.0, 0.0)    # walk east into the window wall
	for i in range(200):
		await tree.physics_frame
	var local := office.to_local(player.position)
	check(local.x < 4.0, "east wall holds (x=%.2f)" % local.x)
	game_input.touch_move = Vector2(0.0, 1.0)    # walk south into the door wall
	for i in range(200):
		await tree.physics_frame
	local = office.to_local(player.position)
	check(local.z < 3.0, "south wall holds (z=%.2f)" % local.z)
	player.free()
	game_input.free()
	office.free()


func test_walking_up_to_things_reports_the_right_hotspot() -> void:
	var office := _make_office()
	var game_input: Node = GameInputScript.new()
	game_input.register_actions()
	tree.root.add_child(game_input)
	var seen: Array = []
	office.hotspot_entered.connect(func(id: String): seen.append(id))
	var player := _make_player(game_input, office.spawn_position())
	for i in range(5):
		await tree.physics_frame
	check(seen.is_empty(), "no hotspot at the spawn point")
	for id in ["shelf", "desk", "door"]:
		var p: Vector3 = OfficeScript.HOTSPOTS[id]
		player.position = office.to_global(Vector3(p.x, 0.05, p.z))
		player.velocity = Vector3.ZERO
		for i in range(6):
			await tree.physics_frame
	check(seen.has("shelf") and seen.has("desk") and seen.has("door"), "each hotspot fires when the player arrives (%s)" % str(seen))
	player.free()
	game_input.free()
	office.free()
