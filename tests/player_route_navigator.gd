extends RefCounted
class_name PlayerRouteNavigator

## Test-only map navigator for authored exits. It plans over the actual map collision
## rectangles and protects every non-target portal; movement is still sent by touch.
const CELL_SIZE := 32.0
const BODY_RADIUS := 16.0
const EXIT_CLEARANCE := 52.0

## Intermediate grid points are clearance waypoints. The final point is the portal
## trigger itself, so it must retain the caller's precise arrival tolerance.
static func waypoint_arrival_radius(requested_near: float, is_final_waypoint: bool, body_radius := BODY_RADIUS) -> float:
	var requested := maxf(0.0, requested_near)
	if is_final_waypoint:
		return requested
	return maxf(requested, maxf(0.0, body_radius) + 4.0)

static func plan(
	map_size: Vector2,
	wall_rects: Array,
	exits: Array,
	origin: Vector2,
	destination: Vector2,
	intended_exit: String,
	cell_size := CELL_SIZE,
	body_radius := BODY_RADIUS,
	exit_clearance := EXIT_CLEARANCE
) -> PackedVector2Array:
	if map_size.x <= 0.0 or map_size.y <= 0.0 or intended_exit.is_empty():
		return PackedVector2Array()
	var cell := maxf(16.0, cell_size)
	var columns := maxi(1, int(ceil(map_size.x / cell)))
	var rows := maxi(1, int(ceil(map_size.y / cell)))
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, columns, rows)
	grid.cell_size = Vector2.ONE * cell
	grid.offset = Vector2.ONE * (cell * 0.5)
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()

	var blockers: Array[Rect2] = []
	for raw_wall in wall_rects:
		var wall: Rect2 = raw_wall
		blockers.append(wall.grow(body_radius + 2.0))
	for exit_data in exits:
		if typeof(exit_data) != TYPE_DICTIONARY:
			continue
		if str(exit_data.get("to", "")) == intended_exit:
			continue
		var portal := Rect2(
			float(exit_data.get("x", 0.0)),
			float(exit_data.get("y", 0.0)),
			float(exit_data.get("w", 0.0)),
			float(exit_data.get("h", 0.0))
		)
		blockers.append(portal.grow(body_radius + exit_clearance))

	for x in range(columns):
		for y in range(rows):
			var id := Vector2i(x, y)
			var point := grid.get_point_position(id)
			var blocked := (
				point.x < body_radius + 2.0
				or point.y < body_radius + 2.0
				or point.x > map_size.x - body_radius - 2.0
				or point.y > map_size.y - body_radius - 2.0
			)
			if not blocked:
				blocked = not point_clear(point, blockers)
			if blocked:
				grid.set_point_solid(id, true)

	var start_id := _nearest_open_id(grid, origin, cell * 3.0)
	var goal_id := _nearest_open_id(grid, destination, cell * 3.0)
	if start_id.x < 0 or goal_id.x < 0:
		return PackedVector2Array()
	var ids := grid.get_id_path(start_id, goal_id)
	if ids.is_empty():
		return PackedVector2Array()
	var raw_path := grid.get_point_path(start_id, goal_id)
	if raw_path.is_empty():
		return PackedVector2Array()

	var simplified := simplify_path(raw_path, blockers, cell * 0.25)
	var result := PackedVector2Array()
	result.append(origin)
	for point in simplified:
		if result[-1].distance_to(point) > 6.0:
			result.append(point)
	if result[-1].distance_to(destination) > 5.0:
		# The final segment intentionally overlaps the selected trigger. Its
		# outer collision edge stops the player while the body enters the portal.
		result.append(destination)
	return result

static func _nearest_open_id(grid: AStarGrid2D, point: Vector2, max_distance: float) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_distance := max_distance * max_distance
	for x in range(grid.region.size.x):
		for y in range(grid.region.size.y):
			var id := Vector2i(x, y)
			if grid.is_point_solid(id):
				continue
			var distance := grid.get_point_position(id).distance_squared_to(point)
			if distance <= best_distance:
				best_distance = distance
				best = id
	return best

static func point_clear(point: Vector2, blockers: Array) -> bool:
	for blocker in blockers:
		var rect: Rect2 = blocker
		if rect.has_point(point):
			return false
	return true

static func segment_clear(a: Vector2, b: Vector2, blockers: Array, sample_step := 8.0) -> bool:
	var distance := a.distance_to(b)
	var samples := maxi(1, int(ceil(distance / maxf(1.0, sample_step))))
	for index in range(1, samples):
		if not point_clear(a.lerp(b, float(index) / float(samples)), blockers):
			return false
	return true

static func simplify_path(path: PackedVector2Array, blockers: Array, sample_step := 8.0) -> PackedVector2Array:
	if path.size() <= 2:
		return path
	var result := PackedVector2Array([path[0]])
	var current := 0
	while current < path.size() - 1:
		var next := path.size() - 1
		while next > current + 1 and not segment_clear(path[current], path[next], blockers, sample_step):
			next -= 1
		result.append(path[next])
		current = next
	return result
