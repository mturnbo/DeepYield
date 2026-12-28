@tool
extends Node3D
## The freighter that visits the trade port: a hauler about 80 m long, a third of the
## arrival ship's length and ten times a mining ship's. Held over the middle of the
## port, it doesn't reach the modules 30 m away on either side. From front to back:
## - A blunt cab with a wheelhouse on its roof and a rectangular radar dish on top.
## - An open truss spine with three racks of cargo containers along each side, two
##   high, in the same material colors as the trade port's crates. Two slots are
##   empty.
## - An engine block with two big engines and a fuel tank on each side.
## It holds above the trade port while trading. Its lowest point is 7 m below the
## origin and the port's crane reaches 23 m, so it clears the crane from 31 m up.
## The bow points along -Z, and the origin is the middle of the spine.
## Distances are in meters.

@export var plating_seed := 5:
	set(value):
		plating_seed = value
		_rebuild()
@export var hull_color := Color("d4713a"):
	set(value):
		hull_color = value
		_rebuild()
@export var panel_color := Color("d9d5ca"):
	set(value):
		panel_color = value
		_rebuild()
@export var frame_color := Color("8a919c"):
	set(value):
		frame_color = value
		_rebuild()
@export var window_color := Color("ffe2a8"):
	set(value):
		window_color = value
		_rebuild()
@export var engine_color := Color("7fd8ff"):
	set(value):
		engine_color = value
		_rebuild()

const DARK := Color("3a3e45")
const PORT_COLOR := Color("ff3b30")
const STARBOARD_COLOR := Color("3bff7a")

const CAB_FRONT := -37.5
const CAB_BACK := -19.5
const CAB_WIDTH := 17.0
const CAB_TOP := 6.5
const CAB_BOTTOM := -6.5
const WHEELHOUSE_TOP := 11.5
const RADAR_WIDTH := 7.0
const RADAR_HEIGHT := 2.6
const RADAR_STRIPS := 7
const RADAR_THICKNESS := 0.25
const ENGINE_FRONT := 19.5
const ENGINE_BACK := 33.5
const ENGINE_WIDTH := 18.0
const ENGINE_TOP := 7.0
const ENGINE_BOTTOM := -7.0
const NOZZLE_LENGTH := 7.5
const TANK_RADIUS := 3.0
const TANK_X := 12.6

const SPINE_HALF := 2.4
const SPINE_PANELS := 8
const BAY_LENGTH := 13.0
const CONTAINER := Vector3(5.8, 5.0, 11.6)
const CONTAINER_X := 5.7
const CONTAINER_Y := 2.7
# The container in each slot: one row per bay from the front, holding left top,
# left bottom, right top and right bottom. A slot with no color is empty.
const NO_CARGO := Color(0, 0, 0, 0)
const CARGO := [
	[Color("e36fa8"), Color("8fa3b8"), Color("a9ddf5"), Color("c0714a")],
	[NO_CARGO, Color("a9ddf5"), Color("8fa3b8"), Color("e36fa8")],
	[Color("a9ddf5"), Color("c0714a"), NO_CARGO, Color("8fa3b8")],
]

var _hull: MeshInstance3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _hull == null:
		_hull = MeshInstance3D.new()
		add_child(_hull)

	var hull := SurfaceTool.new()
	var dark := SurfaceTool.new()
	var panels := SurfaceTool.new()
	var frame := SurfaceTool.new()
	var windows := SurfaceTool.new()
	var engines := SurfaceTool.new()
	var port := SurfaceTool.new()
	var starboard := SurfaceTool.new()
	for st in [hull, dark, panels, frame, windows, engines, port, starboard]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_add_cab(hull, dark, panels, windows)
	_add_spine(frame)
	_add_racks(dark)
	_add_engine_block(hull, dark, panels, engines)
	_add_fuel_tanks(panels, dark)
	_add_navigation_lights(port, starboard)

	var hull_material := MeshBuilder.make_material(hull_color)
	hull_material.albedo_texture = HullBuilder.make_plating_texture(plating_seed)
	hull_material.uv1_scale = Vector3.ONE / HullBuilder.PLATING_TILE
	var mesh := ArrayMesh.new()
	hull.commit(mesh)
	mesh.surface_set_material(0, hull_material)
	for pair in [[dark, DARK], [panels, panel_color], [frame, frame_color]]:
		_commit(pair[0], mesh, MeshBuilder.make_material(pair[1]))
	for pair in [[windows, window_color], [engines, engine_color], [port, PORT_COLOR], [starboard, STARBOARD_COLOR]]:
		_commit(pair[0], mesh, _glow_material(pair[1]))
	_add_cargo(mesh)
	_hull.mesh = mesh


# A blunt nose with a bumper, a wheelhouse with windows on three sides, and an
# airlock hatch on each side.
func _add_cab(hull: SurfaceTool, dark: SurfaceTool, panels: SurfaceTool, windows: SurfaceTool) -> void:
	HullBuilder.loft(hull, [
		[CAB_FRONT, HullBuilder.profile(11.0, 1.0, -5.0, 2.0)],
		[CAB_FRONT + 6.0, HullBuilder.profile(CAB_WIDTH, CAB_TOP, CAB_BOTTOM, 3.0)],
		[CAB_BACK, HullBuilder.profile(CAB_WIDTH, CAB_TOP, CAB_BOTTOM, 3.0)],
	])
	_box(dark, Vector3(12.0, 1.6, 1.2), Vector3(0, -3.0, CAB_FRONT - 0.4))

	var front := CAB_FRONT + 7.5
	var back := CAB_BACK - 2.5
	HullBuilder.loft(panels, [
		[front, HullBuilder.profile(9.0, WHEELHOUSE_TOP - 1.0, CAB_TOP, 1.0)],
		[front + 2.0, HullBuilder.profile(11.0, WHEELHOUSE_TOP, CAB_TOP, 1.0)],
		[back, HullBuilder.profile(11.0, WHEELHOUSE_TOP, CAB_TOP, 1.0)],
	])
	_box(windows, Vector3(7.6, 1.6, 0.3), Vector3(0, CAB_TOP + 2.4, front - 0.1))
	for side in [-1.0, 1.0]:
		_box(windows, Vector3(0.3, 1.6, back - front - 3.5), Vector3(side * 5.5, CAB_TOP + 2.8, (front + 2.0 + back) / 2.0))
		_add_stripe(panels, side * CAB_WIDTH / 2.0, CAB_FRONT + 6.0, CAB_BACK)
		_box(dark, Vector3(0.3, 5.0, 4.0), Vector3(side * (CAB_WIDTH / 2.0 + 0.1), -0.5, CAB_BACK - 5.0))
		_box(panels, Vector3(0.5, 4.2, 3.2), Vector3(side * (CAB_WIDTH / 2.0 + 0.15), -0.5, CAB_BACK - 5.0))
		HullBuilder.add_thruster_cluster(dark, Vector3(side * CAB_WIDTH / 2.0, 1.0, CAB_FRONT + 8.0), side, 1.0, -1.0)
	_add_radar(dark, panels, Vector3(0, WHEELHOUSE_TOP, back - 3.0))


# A wide rectangular radar dish on a short post, facing forward and tilted up a
# little. The dish is a sheet that curves forward toward both ends, with a dark rim
# around it and a feed horn on an arm in front.
func _add_radar(dark: SurfaceTool, panels: SurfaceTool, foot: Vector3) -> void:
	_box(dark, Vector3(2.0, 0.5, 2.0), foot + Vector3(0, 0.25, 0))
	_box(dark, Vector3(0.7, 2.4, 0.7), foot + Vector3(0, 1.2, 0))
	var dish := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(15.0)), foot + Vector3(0, 3.2, 0))
	var strip_width := RADAR_WIDTH / RADAR_STRIPS
	for i in RADAR_STRIPS:
		var left := _radar_curve(-RADAR_WIDTH / 2.0 + i * strip_width)
		var right := _radar_curve(-RADAR_WIDTH / 2.0 + (i + 1) * strip_width)
		var along := right - left
		var half := Vector3(0, RADAR_HEIGHT / 2.0, 0)
		for face in [-1.0, 1.0]:
			var offset := Vector3(0, 0, face * RADAR_THICKNESS / 2.0)
			MeshBuilder.add_quad(panels, dish * (left - half + offset), dish * (right - half + offset), dish * (right + half + offset), dish * (left + half + offset), dish.basis * offset)
		var strip := dish * Transform3D(Basis(Vector3.UP, atan2(-along.z, along.x)), (left + right) / 2.0)
		for y in [-RADAR_HEIGHT / 2.0, RADAR_HEIGHT / 2.0]:
			MeshBuilder.add_box(dark, Vector3(along.length() + 0.1, 0.25, 0.45), strip * Transform3D(Basis(), Vector3(0, y, 0)))
	for side in [-1.0, 1.0]:
		MeshBuilder.add_box(dark, Vector3(0.25, RADAR_HEIGHT + 0.2, 0.45), dish * Transform3D(Basis(), _radar_curve(side * RADAR_WIDTH / 2.0)))
	MeshBuilder.add_strut(dark, dish * Vector3(0, -RADAR_HEIGHT / 2.0, 0), dish * Vector3(0, -0.3, -2.4), 0.25)
	MeshBuilder.add_box(dark, Vector3(0.9, 0.6, 0.6), dish * Transform3D(Basis(), Vector3(0, 0, -2.4)))


# A point on the radar dish's curve, x meters from its middle.
func _radar_curve(x: float) -> Vector3:
	return Vector3(x, 0, -0.1 * x * x)


# Four long rails joined by crossbars and one diagonal per panel on each face.
func _add_spine(frame: SurfaceTool) -> void:
	var step := (ENGINE_FRONT - CAB_BACK) / SPINE_PANELS
	var corners := [
		Vector3(-SPINE_HALF, SPINE_HALF, 0), Vector3(SPINE_HALF, SPINE_HALF, 0),
		Vector3(SPINE_HALF, -SPINE_HALF, 0), Vector3(-SPINE_HALF, -SPINE_HALF, 0),
	]
	for i in corners.size():
		var corner: Vector3 = corners[i]
		var next: Vector3 = corners[(i + 1) % corners.size()]
		MeshBuilder.add_strut(frame, corner + Vector3(0, 0, CAB_BACK), corner + Vector3(0, 0, ENGINE_FRONT), 0.7)
		for panel in SPINE_PANELS:
			var start := Vector3(0, 0, CAB_BACK + panel * step)
			var end := start + Vector3(0, 0, step)
			MeshBuilder.add_strut(frame, corner + end, next + end, 0.45)
			if panel % 2 == 0:
				MeshBuilder.add_strut(frame, corner + start, next + end, 0.35)
			else:
				MeshBuilder.add_strut(frame, next + start, corner + end, 0.35)


# A frame around the cargo at each end of every bay, with a shelf between the two levels.
func _add_racks(dark: SurfaceTool) -> void:
	var half_width := CONTAINER_X + CONTAINER.x / 2.0 + 0.4
	var half_height := CONTAINER_Y + CONTAINER.y / 2.0 + 0.4
	for i in CARGO.size() + 1:
		var z := CAB_BACK + i * BAY_LENGTH
		for y in [-half_height, 0.0, half_height]:
			_box(dark, Vector3(half_width * 2.0, 0.6, 0.8), Vector3(0, y, z))
		for x in [-half_width, half_width]:
			_box(dark, Vector3(0.6, half_height * 2.0 + 0.6, 0.8), Vector3(x, 0, z))


# Containers of one color share a surface. Each has a dark frame at both ends and
# two ribs in between.
func _add_cargo(mesh: ArrayMesh) -> void:
	var by_color := {}
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bay in CARGO.size():
		for slot in 4:
			var color: Color = CARGO[bay][slot]
			if color == NO_CARGO:
				continue
			if not by_color.has(color):
				by_color[color] = SurfaceTool.new()
				by_color[color].begin(Mesh.PRIMITIVE_TRIANGLES)
			var x := CONTAINER_X * (-1.0 if slot < 2 else 1.0)
			var y := CONTAINER_Y * (1.0 if slot % 2 == 0 else -1.0)
			var center := Vector3(x, y, CAB_BACK + (bay + 0.5) * BAY_LENGTH)
			_box(by_color[color], CONTAINER, center)
			for end in [-1.0, 1.0]:
				_box(trim, Vector3(CONTAINER.x + 0.15, CONTAINER.y + 0.15, 0.4), center + Vector3(0, 0, end * (CONTAINER.z / 2.0 - 0.15)))
				_box(by_color[color], Vector3(CONTAINER.x + 0.2, CONTAINER.y + 0.2, 0.5), center + Vector3(0, 0, end * CONTAINER.z / 6.0))
	for color in by_color:
		_commit(by_color[color], mesh, MeshBuilder.make_material(color))
	_commit(trim, mesh, MeshBuilder.make_material(DARK))


# The block tapers toward two engines.
func _add_engine_block(hull: SurfaceTool, dark: SurfaceTool, panels: SurfaceTool, engines: SurfaceTool) -> void:
	HullBuilder.loft(hull, [
		[ENGINE_FRONT, HullBuilder.profile(ENGINE_WIDTH, ENGINE_TOP, ENGINE_BOTTOM, 3.0)],
		[ENGINE_BACK - 4.0, HullBuilder.profile(ENGINE_WIDTH, ENGINE_TOP, ENGINE_BOTTOM, 3.0)],
		[ENGINE_BACK, HullBuilder.profile(ENGINE_WIDTH - 3.0, ENGINE_TOP - 1.5, ENGINE_BOTTOM + 1.5, 3.0)],
	])
	for side in [-1.0, 1.0]:
		_add_stripe(panels, side * ENGINE_WIDTH / 2.0, ENGINE_FRONT, ENGINE_BACK - 4.0)
		var back := HullBuilder.basis_toward(Vector3.BACK)
		HullBuilder.add_prism_at(dark, Transform3D(back, Vector3(side * 4.6, 0, ENGINE_BACK)), 16, 3.2, 4.3, 0.0, NOZZLE_LENGTH)
		HullBuilder.add_prism_at(engines, Transform3D(back, Vector3(side * 4.6, 0, ENGINE_BACK + NOZZLE_LENGTH)), 16, 3.7, 3.7, 0.0, 0.2)
		HullBuilder.add_thruster_cluster(dark, Vector3(side * ENGINE_WIDTH / 2.0, 4.0, ENGINE_BACK - 6.0), side, 1.0, 1.0)


# A pale stripe painted along one side of the hull.
func _add_stripe(panels: SurfaceTool, x: float, front: float, back: float) -> void:
	_box(panels, Vector3(0.12, 1.1, back - front), Vector3(x, 2.7, (front + back) / 2.0))


# A tank beside the engine block on each side, held by two dark bands.
func _add_fuel_tanks(panels: SurfaceTool, dark: SurfaceTool) -> void:
	var back := HullBuilder.basis_toward(Vector3.BACK)
	for side in [-1.0, 1.0]:
		var front := Vector3(side * TANK_X, -1.5, ENGINE_FRONT + 0.5)
		HullBuilder.add_prism_at(panels, Transform3D(back, front), 16, 1.6, TANK_RADIUS, 0.0, 1.6)
		HullBuilder.add_prism_at(panels, Transform3D(back, front), 16, TANK_RADIUS, TANK_RADIUS, 1.6, 10.4)
		HullBuilder.add_prism_at(panels, Transform3D(back, front), 16, TANK_RADIUS, 1.6, 10.4, 12.0)
		for z in [3.0, 8.5]:
			HullBuilder.add_prism_at(dark, Transform3D(back, front), 16, TANK_RADIUS + 0.15, TANK_RADIUS + 0.15, z, z + 0.7)
			_box(dark, Vector3(2.0, 1.0, 0.7), front + Vector3(-side * 3.4, 0, z + 0.35))


func _add_navigation_lights(port: SurfaceTool, starboard: SurfaceTool) -> void:
	for side in [-1.0, 1.0]:
		var lights: SurfaceTool = port if side < 0.0 else starboard
		_box(lights, Vector3.ONE * 0.8, Vector3(side * (CAB_WIDTH / 2.0 + 0.3), 3.0, CAB_BACK - 1.5))
		_box(lights, Vector3.ONE * 0.8, Vector3(side * (ENGINE_WIDTH / 2.0 + 0.3), 3.2, ENGINE_FRONT + 1.5))


func _box(st: SurfaceTool, size: Vector3, center: Vector3) -> void:
	MeshBuilder.add_box(st, size, Transform3D(Basis(), center))


func _commit(st: SurfaceTool, mesh: ArrayMesh, material: StandardMaterial3D) -> void:
	st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func _glow_material(color: Color) -> StandardMaterial3D:
	var material := MeshBuilder.make_material(color)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.5
	return material
