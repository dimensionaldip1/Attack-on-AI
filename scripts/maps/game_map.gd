extends Node2D
class_name GameMap
# 32x18 tile grid map (1280x720) with 90-degree paths, hills, and base HP bar.

const TILE_SIZE := 40.0
const GRID_COLS := 32
const GRID_ROWS := 18
const GRID_ORIGIN := Vector2.ZERO

var map_id: String = "snowy"
var paths: Array[Path2D] = []
var build_pads: Array[Vector2] = []
var pad_types: Array[String] = [] # "ground", "hill", "path", "base"
var pad_occupied: Array[bool] = []
var base_position: Vector2 = Vector2(860, 380)
var base_hp: int = GameData.STARTING_LIVES
var base_max_hp: int = GameData.STARTING_LIVES

var hovered_pad_index: int = -1
var hovered_pad_valid: bool = false
var placement_preview_range: float = 0.0

var _decorations: Array[Dictionary] = []

func set_base_hp(hp: int, max_hp: int) -> void:
	base_hp = hp
	base_max_hp = maxi(1, max_hp)
	queue_redraw()

func setup_map(p_map_id: String) -> void:
	map_id = p_map_id
	for p in paths:
		if is_instance_valid(p):
			p.queue_free()
	paths.clear()
	build_pads.clear()
	pad_types.clear()
	pad_occupied.clear()
	_decorations.clear()

	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			build_pads.append(_cell_center(c, r))
			pad_types.append("ground")
			pad_occupied.append(false)

	if map_id == "snowy":
		_setup_snowy_map()
	else:
		_setup_woods_map()

	queue_redraw()

func _cell_center(col: int, row: int) -> Vector2:
	return GRID_ORIGIN + Vector2((float(col) + 0.5) * TILE_SIZE, (float(row) + 0.5) * TILE_SIZE)

func _cell_idx(col: int, row: int) -> int:
	return row * GRID_COLS + col

func _carve_grid_path(waypoints: Array[Vector2i]) -> Path2D:
	var p := Path2D.new()
	var curve := Curve2D.new()
	for i in range(waypoints.size()):
		var wp := waypoints[i]
		curve.add_point(_cell_center(wp.x, wp.y))
		if i < waypoints.size() - 1:
			var nxt := waypoints[i + 1]
			var curr := wp
			while curr != nxt:
				_mark_path_cell(curr.x, curr.y)
				if curr.x != nxt.x:
					curr.x += 1 if curr.x < nxt.x else -1
				elif curr.y != nxt.y:
					curr.y += 1 if curr.y < nxt.y else -1
			_mark_path_cell(nxt.x, nxt.y)
	p.curve = curve
	add_child(p)
	paths.append(p)
	return p

func _mark_path_cell(col: int, row: int) -> void:
	if col < 0 or col >= GRID_COLS or row < 0 or row >= GRID_ROWS:
		return
	var idx := _cell_idx(col, row)
	pad_types[idx] = "path"
	pad_occupied[idx] = true

func _mark_hill_cells(cells: Array[Vector2i]) -> void:
	for cell in cells:
		if cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS:
			var idx := _cell_idx(cell.x, cell.y)
			if pad_types[idx] == "ground":
				pad_types[idx] = "hill"

func _setup_snowy_map() -> void:
	_carve_grid_path([
		Vector2i(0, 3),
		Vector2i(6, 3),
		Vector2i(6, 13),
		Vector2i(12, 13),
		Vector2i(12, 4),
		Vector2i(18, 4),
		Vector2i(18, 11),
		Vector2i(21, 11)
	])
	var base_cell := Vector2i(21, 11)
	base_position = _cell_center(base_cell.x, base_cell.y)
	pad_types[_cell_idx(base_cell.x, base_cell.y)] = "base"

	_mark_hill_cells([
		Vector2i(5, 4), Vector2i(5, 12), Vector2i(7, 12),
		Vector2i(11, 12), Vector2i(13, 12), Vector2i(11, 5),
		Vector2i(13, 5), Vector2i(17, 5), Vector2i(17, 10),
		Vector2i(19, 10), Vector2i(9, 8), Vector2i(15, 8),
		Vector2i(23, 9), Vector2i(23, 13)
	])
	_generate_scenery(Color(0.55, 0.70, 0.82), Color(0.72, 0.82, 0.92), 42)

func _setup_woods_map() -> void:
	# North trail
	_carve_grid_path([
		Vector2i(0, 3),
		Vector2i(6, 3),
		Vector2i(6, 6),
		Vector2i(17, 6),
		Vector2i(17, 9),
		Vector2i(21, 9)
	])
	# South trail
	_carve_grid_path([
		Vector2i(0, 14),
		Vector2i(6, 14),
		Vector2i(6, 11),
		Vector2i(17, 11),
		Vector2i(17, 9),
		Vector2i(21, 9)
	])
	var base_cell := Vector2i(21, 9)
	base_position = _cell_center(base_cell.x, base_cell.y)
	pad_types[_cell_idx(base_cell.x, base_cell.y)] = "base"

	_mark_hill_cells([
		Vector2i(5, 4), Vector2i(7, 5), Vector2i(13, 5),
		Vector2i(5, 13), Vector2i(7, 12), Vector2i(13, 12),
		Vector2i(8, 8), Vector2i(11, 8), Vector2i(11, 9),
		Vector2i(14, 8), Vector2i(19, 7), Vector2i(19, 11),
		Vector2i(23, 7), Vector2i(23, 11)
	])
	_generate_scenery(Color(0.11, 0.23, 0.12), Color(0.24, 0.40, 0.20), 99)

func _generate_scenery(c1: Color, c2: Color, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	# Fill background props, denser behind the base on the right
	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			var idx := _cell_idx(c, r)
			if pad_types[idx] != "ground":
				continue
			var chance := 0.55 if c >= 22 else 0.14
			if rng.randf() < chance:
				var center := _cell_center(c, r)
				_decorations.append({
					"pos": center + Vector2(rng.randf_range(-8, 8), rng.randf_range(-8, 8)),
					"r": rng.randf_range(10.0, 16.0),
					"col": c1 if rng.randf() < 0.6 else c2
				})

func is_pad_compatible(idx: int, requires_hill: bool) -> bool:
	if idx < 0 or idx >= pad_types.size():
		return false
	if pad_types[idx] in ["path", "base"]:
		return false
	return (pad_types[idx] == "hill") == requires_hill

func find_nearest_free_pad(world_pos: Vector2, _max_dist: float = 34.0) -> int:
	var local := world_pos - GRID_ORIGIN
	var col := int(floor(local.x / TILE_SIZE))
	var row := int(floor(local.y / TILE_SIZE))
	if col < 0 or col >= GRID_COLS or row < 0 or row >= GRID_ROWS:
		return -1
	var idx := _cell_idx(col, row)
	if pad_occupied[idx]:
		return -1
	return idx

func set_pad_occupied(idx: int, occupied: bool) -> void:
	if idx >= 0 and idx < pad_occupied.size():
		if pad_types[idx] in ["path", "base"]:
			pad_occupied[idx] = true
		else:
			pad_occupied[idx] = occupied
		queue_redraw()

func update_hover(world_pos: Vector2, preview_range: float, requires_hill: bool = false) -> void:
	var new_idx := find_nearest_free_pad(world_pos)
	var valid := new_idx != -1 and is_pad_compatible(new_idx, requires_hill)
	if new_idx != hovered_pad_index or valid != hovered_pad_valid or not is_equal_approx(preview_range, placement_preview_range):
		hovered_pad_index = new_idx
		hovered_pad_valid = valid
		placement_preview_range = preview_range
		queue_redraw()

func _draw() -> void:
	var m_info: Dictionary = GameData.MAPS[map_id]
	draw_rect(Rect2(0, 0, 1280, 720), m_info["bg_color"], true)

	# Scenery
	for dec in _decorations:
		draw_circle(dec["pos"], dec["r"], dec["col"])

	# Grid tiles
	for i in range(build_pads.size()):
		var center := build_pads[i]
		var rect := Rect2(center.x - TILE_SIZE * 0.5, center.y - TILE_SIZE * 0.5, TILE_SIZE, TILE_SIZE)
		var p_type := pad_types[i]

		if p_type == "hill":
			var hill_col := Color(0.56, 0.44, 0.28, 0.82) if not pad_occupied[i] else Color(0.35, 0.28, 0.18, 0.45)
			draw_rect(rect.grow(-2.0), hill_col, true)
			draw_rect(rect.grow(-2.0), Color(0.95, 0.80, 0.35, 0.65), false, 1.5)
			if not pad_occupied[i]:
				var tri := PackedVector2Array([
					center + Vector2(0, -10),
					center + Vector2(-10, 8),
					center + Vector2(10, 8)
				])
				draw_colored_polygon(tri, Color(0.95, 0.82, 0.40, 0.55))
		elif p_type == "ground":
			draw_rect(rect, Color(1, 1, 1, 0.08), false, 1.0)

		if i == hovered_pad_index:
			var h_col := Color(0.35, 1.0, 0.45, 0.90) if hovered_pad_valid else Color(1.0, 0.25, 0.25, 0.90)
			draw_rect(rect.grow(-1.5), Color(h_col.r, h_col.g, h_col.b, 0.25), true)
			draw_rect(rect.grow(-1.5), h_col, false, 2.2)

	# Draw borders before fills so path junctions merge cleanly
	for p in paths:
		var pts := p.curve.get_baked_points()
		if pts.size() >= 2:
			draw_polyline(pts, m_info["path_border"], 36.0, true)
	for p in paths:
		var pts := p.curve.get_baked_points()
		if pts.size() >= 2:
			draw_polyline(pts, m_info["path_color"], 28.0, true)

	# Entry portals
	for i in range(paths.size()):
		var start_pt := paths[i].curve.get_point_position(0)
		draw_circle(start_pt, 16.0, Color(0.85, 0.22, 0.28))
		draw_arc(start_pt, 16.0, 0.0, TAU, 24, Color.WHITE, 2.0)

	# Range preview
	if hovered_pad_index != -1 and placement_preview_range > 0.0:
		var hpos := build_pads[hovered_pad_index]
		var p_col := Color(0.35, 0.95, 0.45) if hovered_pad_valid else Color(1.0, 0.25, 0.25)
		draw_circle(hpos, placement_preview_range, Color(p_col.r, p_col.g, p_col.b, 0.12))
		draw_arc(hpos, placement_preview_range, 0.0, TAU, 48, Color(p_col.r, p_col.g, p_col.b, 0.75), 2.0)

	# Base + HP bar
	draw_rect(Rect2(base_position.x - 22, base_position.y - 22, 44, 44), Color(0.18, 0.38, 0.68), true)
	draw_rect(Rect2(base_position.x - 22, base_position.y - 22, 44, 44), Color(0.75, 0.90, 1.0), false, 3.0)
	draw_circle(base_position, 9.0, Color(0.95, 0.85, 0.30))

	var hp_ratio := clampf(float(base_hp) / float(base_max_hp), 0.0, 1.0)
	var bar_w := 56.0
	var bar_pos := base_position + Vector2(-bar_w * 0.5, -34.0)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 8.0)), Color(0.1, 0.1, 0.15, 0.90), true)
	var bar_col := Color(0.22, 0.88, 0.38) if hp_ratio > 0.4 else Color(0.95, 0.25, 0.25)
	draw_rect(Rect2(bar_pos, Vector2(bar_w * hp_ratio, 8.0)), bar_col, true)
	draw_rect(Rect2(bar_pos, Vector2(bar_w, 8.0)), Color.WHITE, false, 1.0)
	var font := ThemeDB.fallback_font
	if font != null:
		draw_string(font, base_position + Vector2(-24.0, -38.0), "HP %d/%d" % [base_hp, base_max_hp], HORIZONTAL_ALIGNMENT_CENTER, 52.0, 11, Color.WHITE)
