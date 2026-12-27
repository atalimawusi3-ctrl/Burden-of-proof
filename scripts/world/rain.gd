extends GPUParticles3D
## Rain that falls around a target (the player), so only the nearby area is simulated.
## Its density follows the world's rain level, so it starts and stops gradually.

const AREA_HALF_SIZE := 18.0
const HEIGHT_ABOVE_TARGET := 12.0
const FALL_SPEED_MIN := 16.0
const FALL_SPEED_MAX := 20.0

var target: Node3D
var clock: Node  ## the WorldClock; the rain follows its rain level (0 = dry)
var indoors := false  ## no rain particles while the player is inside the office


func _ready() -> void:
	amount = 900
	lifetime = 0.9
	local_coords = false
	fixed_fps = 30
	visibility_aabb = AABB(Vector3(-AREA_HALF_SIZE, -16.0, -AREA_HALF_SIZE), Vector3(AREA_HALF_SIZE * 2.0, 20.0, AREA_HALF_SIZE * 2.0))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(AREA_HALF_SIZE, 0.5, AREA_HALF_SIZE)
	process.direction = Vector3(0.12, -1.0, 0.0)
	process.spread = 0.0
	process.initial_velocity_min = FALL_SPEED_MIN
	process.initial_velocity_max = FALL_SPEED_MAX
	process.gravity = Vector3.ZERO
	process_material = process

	var streak := QuadMesh.new()
	streak.size = Vector2(0.025, 0.55)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.62, 0.71, 0.8, 0.28)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	streak.material = material
	draw_pass_1 = streak


func _process(_delta: float) -> void:
	if clock != null:
		emitting = clock.rain > 0.02 and not indoors
		amount_ratio = clampf(clock.rain, 0.05, 1.0)
	if target != null:
		global_position = target.global_position + Vector3(0.0, HEIGHT_ABOVE_TARGET, 0.0)
