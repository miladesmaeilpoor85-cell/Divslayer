extends RefCounted
## QA-only A* navigator over the live map collision rectangles and authored exits.
## It returns waypoints only; movement is still applied through the real Player controls.

const CELL_SIZE := 32.0
const BODY_RADIUS := 16.0
const EXIT_CLEARANCE := 52.0
const MIN_CELL_SIZE := 16.0

static func plan(
	map_size: Vector2,
	wall_rows: Array,
	exit_rows: Array,
	origin: Vector2,
	destination: Vector2,
	intended_exit := "",
	cell_size := CELL_SIZE,
	body_radius := BODY_RADIUS,
	exit_clearance := EXIT_CLEARANCE
) -> PackedVector2Array:
	if map_size.x <= 0.0 or map_size.y <= 0.0:
		return PackedVector2Array()
	if not _finite_vector(map_size) or not _finite_vector(origin) or not _finite_vector(destination):
		return PackedVector2Array()

	var cell := maxf(MIN_CELL_SIZE, cell_size)
	var safe_radius := maxf(0.0, body_radius)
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

	var intended_opening := selected_exit_opening(exit_rows, str(intended_exit), safe_radius)
	var blockers := blocker_rects(wall_rows, exit_rows, str(intended_exit), safe_radius, exit_clearance)
	for x in range(columns):
		for y in range(rows):
			var id := Vector2i(x, y)
			var point := grid.get_point_position(id)
			var inside_exit_approach := intended_opening.has_area() and intended_opening.has_point(point)
			var blocked := not inside_exit_approach and (
				point.x < safe_radius + 2.0
				or point.y < safe_radius + 2.0
				or point.x > map_size.x - safe_radius - 2.0
				or point.y > map_size.y - safe_radius - 2.0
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
	var result := PackedVector2Array([origin])
	var first_index := 0
	# Skip the grid's start-cell center only when the direct segment from the
	# real player position to the following waypoint is collision-clear. This
	# keeps a straight open-area route aligned with the actual target vector.
	if simplified.size() > 1 and segment_clear(origin, simplified[1], blockers, cell * 0.25):
		first_index = 1
	for index in range(first_index, simplified.size()):
		var point: Vector2 = simplified[index]
		if result[-1].distance_to(point) > 6.0:
			result.append(point)
	# Only append the exact target when the final segment is collision-clear.
	# Otherwise the final grid waypoint remains a safe staging point near it.
	if result[-1].distance_to(destination) > 5.0 and segment_clear(result[-1], destination, blockers, cell * 0.25):
		result.append(destination)
	return result


static func blocker_rects(
	wall_rows: Array,
	exit_rows: Array,
	intended_exit := "",
	body_radius := BODY_RADIUS,
	exit_clearance := EXIT_CLEARANCE
) -> Array[Rect2]:
	var blockers: Array[Rect2] = []
	var wall_margin := maxf(0.0, body_radius) + 2.0
	var portal_margin := maxf(0.0, body_radius) + maxf(0.0, exit_clearance)
	var intended_opening := selected_exit_opening(exit_rows, str(intended_exit), body_radius)
	for row in wall_rows:
		var wall := _row_rect(row)
		if wall.size.x > 0.0 and wall.size.y > 0.0:
			_append_wall_with_portal_gap(blockers, wall.grow(wall_margin), intended_opening)
	for row in exit_rows:
		if not row is Dictionary:
			continue
		# Keep only the selected destination portal open. An empty destination
		# means this route stays on the current map and avoids every exit.
		if not intended_exit.is_empty() and str(row.get("to", "")) == intended_exit:
			continue
		var portal := _row_rect(row)
		if portal.size.x > 0.0 and portal.size.y > 0.0:
			blockers.append(portal.grow(portal_margin))
	return blockers


static func selected_exit_opening(exit_rows: Array, intended_exit: String, body_radius := BODY_RADIUS) -> Rect2:
	if intended_exit.is_empty():
		return Rect2()
	for row in exit_rows:
		if not row is Dictionary or str(row.get("to", "")) != intended_exit:
			continue
		var portal := _row_rect(row)
		if portal.size.x > 0.0 and portal.size.y > 0.0:
			# Include enough clearance for the hero's center to reach the trigger
			# through the thick outer-boundary collision rectangle.
			return portal.grow(maxf(0.0, body_radius) + 4.0)
	return Rect2()


static func _append_wall_with_portal_gap(blockers: Array[Rect2], wall: Rect2, opening: Rect2) -> void:
	if not opening.has_area():
		blockers.append(wall)
		return
	var cut := wall.intersection(opening)
	if cut.size.x <= 0.0 or cut.size.y <= 0.0:
		blockers.append(wall)
		return
	# Split the expanded wall into up to four rectangles around the selected
	# portal corridor; every other boundary and internal wall remains blocked.
	if cut.position.y > wall.position.y:
		blockers.append(Rect2(wall.position.x, wall.position.y, wall.size.x, cut.position.y - wall.position.y))
	if cut.end.y < wall.end.y:
		blockers.append(Rect2(wall.position.x, cut.end.y, wall.size.x, wall.end.y - cut.end.y))
	if cut.position.x > wall.position.x:
		blockers.append(Rect2(wall.position.x, cut.position.y, cut.position.x - wall.position.x, cut.size.y))
	if cut.end.x < wall.end.x:
		blockers.append(Rect2(cut.end.x, cut.position.y, wall.end.x - cut.end.x, cut.size.y))


static func _row_rect(row: Variant) -> Rect2:
	if row is Rect2:
		return row
	if not row is Dictionary:
		return Rect2()
	for key in ["x", "y", "w", "h"]:
		if not _finite_number(row.get(key)):
			return Rect2()
	var rect := Rect2(float(row.x), float(row.y), float(row.w), float(row.h))
	return rect if rect.size.x > 0.0 and rect.size.y > 0.0 else Rect2()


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
	return point_clear(b, blockers)


static func path_clear(path: PackedVector2Array, blockers: Array, sample_step := 8.0) -> bool:
	if path.size() < 2:
		return not path.is_empty() and point_clear(path[0], blockers)
	for index in range(path.size() - 1):
		if not segment_clear(path[index], path[index + 1], blockers, sample_step):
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


static func _finite_number(value: Variant) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value))


static func _finite_vector(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y)
