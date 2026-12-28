class_name HullBuilder
## Shared pieces for the large ships: plated hulls joined from cross-sections, pipes
## and maneuvering thrusters. Distances are in meters.

# The hull plating is a generated image of a grid of plates, repeated every
# PLATING_TILE meters. Each plate is PLATING_LENGTH long along the hull and
# PLATING_HEIGHT across it.
const PLATING_TILE := 24.0
const PLATING_LENGTH := 8.0
const PLATING_HEIGHT := 6.0
const PLATING_PIXELS := 768


# An even grid of large metal plates, each a slightly different shade, with dark
# welded seams between them. The image repeats every PLATING_TILE meters.
static func make_plating_texture(plating_seed: int) -> ImageTexture:
	var image := Image.create(PLATING_PIXELS, PLATING_PIXELS, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = plating_seed
	var pixels_per_meter := PLATING_PIXELS / PLATING_TILE
	var plate_length := int(PLATING_LENGTH * pixels_per_meter)
	var plate_height := int(PLATING_HEIGHT * pixels_per_meter)
	var seam := 2
	var seam_color := Color(0.72, 0.72, 0.72)
	for x in range(0, PLATING_PIXELS, plate_length):
		for y in range(0, PLATING_PIXELS, plate_height):
			var shade := rng.randf_range(0.95, 1.0)
			image.fill_rect(Rect2i(x, y, plate_length, plate_height), Color(shade, shade, shade))
			image.fill_rect(Rect2i(x, y, seam, plate_height), seam_color)
			image.fill_rect(Rect2i(x, y, plate_length, seam), seam_color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# A block of maneuvering thrusters on the hull, with a nozzle pointing out from the
# side, one up or down, and one forward or back.
static func add_thruster_cluster(dark: SurfaceTool, on_hull: Vector3, side: float, up: float, along: float) -> void:
	var center := on_hull + Vector3(side * 1.2, 0, 0)
	MeshBuilder.add_box(dark, Vector3.ONE * 2.4, Transform3D(Basis(), center))
	for direction in [Vector3(side, 0, 0), Vector3(0, up, 0), Vector3(0, 0, along)]:
		add_prism_at(dark, Transform3D(basis_toward(direction), center + direction * 1.2), 8, 0.35, 0.6, 0.0, 0.8)


# A pipe running in a straight line between two points.
static func add_tube(st: SurfaceTool, from: Vector3, to: Vector3, radius: float) -> void:
	var along := to - from
	add_prism_at(st, Transform3D(basis_toward(along.normalized()), from), 12, radius, radius, 0.0, along.length())


# A prism like MeshBuilder.add_prism, placed by a transform.
static func add_prism_at(st: SurfaceTool, xform: Transform3D, sides: int, bottom_radius: float, top_radius: float, bottom_y: float, top_y: float) -> void:
	var prism := SurfaceTool.new()
	prism.begin(Mesh.PRIMITIVE_TRIANGLES)
	MeshBuilder.add_prism(prism, sides, bottom_radius, top_radius, bottom_y, top_y, PI / sides)
	st.append_from(prism.commit(), 0, xform)


# A turn that points +Y along the given direction.
static func basis_toward(direction: Vector3) -> Basis:
	if direction.dot(Vector3.UP) < -0.99:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, direction))


# A cross-section with its four corners cut at 45 degrees, as (x, y) points going around it.
static func profile(width: float, top: float, bottom: float, cut: float) -> Array:
	var half := width / 2.0
	return [
		Vector2(-half + cut, top), Vector2(half - cut, top), Vector2(half, top - cut),
		Vector2(half, bottom + cut), Vector2(half - cut, bottom), Vector2(-half + cut, bottom),
		Vector2(-half, bottom + cut), Vector2(-half, top - cut),
	]


# Joins cross-sections placed one after another along Z into a closed, flat-shaded
# solid. Each station is [z, profile]; every profile has the same number of points.
# The hull plating is laid out along the faces: on the sides, across along Z and up
# by the distance around the profile; on the end caps, flat across X and Y.
static func loft(st: SurfaceTool, stations: Array) -> void:
	var rings := []
	var centers := []
	var around := []
	for station in stations:
		var ring := []
		var middle := Vector2.ZERO
		for point in station[1]:
			ring.append(Vector3(point.x, point.y, station[0]))
			middle += point
		middle /= station[1].size()
		rings.append(ring)
		centers.append(Vector3(middle.x, middle.y, station[0]))
		# The distance around the profile to each point, ending back at the first.
		var distances := [0.0]
		for i in ring.size():
			distances.append(distances[i] + ring[i].distance_to(ring[(i + 1) % ring.size()]))
		around.append(distances)

	for k in rings.size() - 1:
		var front: Array = rings[k]
		var back: Array = rings[k + 1]
		var axis: Vector3 = (centers[k] + centers[k + 1]) / 2.0
		for i in front.size():
			var j := (i + 1) % front.size()
			var middle: Vector3 = (front[i] + front[j] + back[i] + back[j]) / 4.0
			var outward := Vector3(middle.x - axis.x, middle.y - axis.y, 0)
			var corners := [front[i], front[j], back[j], back[i]]
			var uvs := [
				Vector2(front[i].z, around[k][i]), Vector2(front[j].z, around[k][i + 1]),
				Vector2(back[j].z, around[k + 1][i + 1]), Vector2(back[i].z, around[k + 1][i]),
			]
			_add_plated_triangle(st, [corners[0], corners[1], corners[2]], [uvs[0], uvs[1], uvs[2]], outward)
			_add_plated_triangle(st, [corners[0], corners[2], corners[3]], [uvs[0], uvs[2], uvs[3]], outward)

	for pair in [[rings[0], centers[0], Vector3.FORWARD], [rings[rings.size() - 1], centers[centers.size() - 1], Vector3.BACK]]:
		var ring: Array = pair[0]
		var center: Vector3 = pair[1]
		for i in ring.size():
			var points := [center, ring[i], ring[(i + 1) % ring.size()]]
			var uvs := []
			for point in points:
				uvs.append(Vector2(point.x, point.y))
			_add_plated_triangle(st, points, uvs, pair[2])


# Like MeshBuilder.add_triangle, with a plating UV at each corner.
static func _add_plated_triangle(st: SurfaceTool, points: Array, uvs: Array, outward: Vector3) -> void:
	var cross: Vector3 = (points[1] - points[0]).cross(points[2] - points[0])
	var order := [0, 1, 2]
	if cross.dot(outward) > 0.0:
		order = [0, 2, 1]
		cross = -cross
	var normal := -cross.normalized()
	for index in order:
		st.set_normal(normal)
		st.set_uv(uvs[index])
		st.add_vertex(points[index])
