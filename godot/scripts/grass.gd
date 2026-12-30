class_name Grass
extends Node3D
## Tufts of grass on the lawn. Tufts vanish when the ground under them is dug.

const COUNT := 90000
const PATCH := 4.0  # metres per batch, so off-screen batches can be skipped

var _positions := PackedVector2Array()
var _batches: Array[MultiMesh] = []
var _where: Array[Vector2i] = []   # tuft -> (batch, index in batch)
var _wanted := true
var _daylight := true
var _cells := {}                   # 1 m cell -> tuft ids


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	var patches := {}
	for i in COUNT:
		var p := Vector2(rng.randf_range(-7.9, 7.9), rng.randf_range(-8.9, 8.9))
		if Yard.is_occupied(p.x, p.y, 0.0) and absf(p.x) < 7.3 and absf(p.y) < 8.3:
			continue
		var key := Vector2i((p / PATCH).floor())
		if not patches.has(key):
			patches[key] = PackedInt32Array()
		patches[key].append(_positions.size())
		var cell := Vector2i(p.floor())
		if not _cells.has(cell):
			_cells[cell] = PackedInt32Array()
		_cells[cell].append(_positions.size())
		_positions.append(p)
	_where.resize(_positions.size())
	var tuft := _make_tuft(rng)
	for ids: PackedInt32Array in patches.values():
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = tuft
		multi.instance_count = ids.size()
		for i in ids.size():
			var id := ids[i]
			var p := _positions[id]
			var s := 0.6 + rng.randf() ** 2 * 1.3
			var turn := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, s, 1.0))
			multi.set_instance_transform(i, Transform3D(turn, Vector3(p.x, 0.0, p.y)))
			multi.set_instance_color(i, _tint(rng))
			_where[id] = Vector2i(_batches.size(), i)
		var node := MultiMeshInstance3D.new()
		node.multimesh = multi
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_batches.append(multi)


func set_daylight(on: bool) -> void:
	_daylight = on
	visible = _wanted and _daylight


## Shows only a share of the tufts. They are in random order, so it thins evenly.
func set_density(share: float) -> void:
	_wanted = share > 0.0
	visible = _wanted and _daylight
	for batch in _batches:
		batch.visible_instance_count = int(batch.instance_count * share)


## Removes every tuft whose ground is already gone, for a loaded save.
func trim_all(terrain: Terrain) -> void:
	for cell: Vector2i in _cells.keys():
		_trim_cell(cell, terrain)


func trim(center: Vector3, radius: float, terrain: Terrain) -> void:
	if center.y + radius < -0.2:
		return
	var reach := radius + 0.3
	for z in range(floori(center.z - reach), floori(center.z + reach) + 1):
		for x in range(floori(center.x - reach), floori(center.x + reach) + 1):
			_trim_cell(Vector2i(x, z), terrain)


func _trim_cell(cell: Vector2i, terrain: Terrain) -> void:
	var gone := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	var kept := PackedInt32Array()
	for id: int in _cells.get(cell, PackedInt32Array()):
		var p := _positions[id]
		if terrain.density_at(Vector3(p.x, -0.04, p.y)) > 0.05:
			kept.append(id)
		else:
			_batches[_where[id].x].set_instance_transform(_where[id].y, gone)
	_cells[cell] = kept


func _tint(rng: RandomNumberGenerator) -> Color:
	# Same hue, saturation and lightness ranges as the original lawn.
	var l := rng.randf_range(0.26, 0.48)
	var v := l + rng.randf_range(0.36, 0.58) * l
	return Color.from_hsv(rng.randf_range(0.185, 0.253), 2.0 * (1.0 - l / v), v).srgb_to_linear()


func _make_tuft(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var side := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
		var out := side.cross(Vector3.UP)
		var root := Vector3(rng.randf_range(-0.03, 0.03), -0.01, rng.randf_range(-0.03, 0.03))
		var width := side * rng.randf_range(0.003, 0.006)
		var tall := rng.randf_range(0.035, 0.07)
		var tip := root + Vector3.UP * tall + out * tall * 0.45
		for v: Array in [[root - width, 0.5], [root + width, 0.6], [tip, 1.25]]:
			st.set_normal(out)
			st.set_color(Color(1, 1, 1) * v[1])
			st.add_vertex(v[0])
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/grass.gdshader")
	mesh.surface_set_material(0, mat)
	return mesh
