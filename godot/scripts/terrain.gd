class_name Terrain
extends Node3D
## Diggable ground stored as true 3D voxels, so tunnels and overhangs work.
##
## The ground is 35 km deep, so it is split into slabs 4 m tall. Only slabs near
## the player are shown, and only slabs that have been dug are stored: all other
## ground is worked out when it is needed.
##
## Positions lose precision far from the scene's origin, so the scene is
## re-centred on the way down. "base" is the slab that sits at y = 0 right now.
## Functions here take scene positions; sample row 0 is the lawn.

signal generated
signal recentred

const VOXEL := 0.25                      # metres between samples
const CHUNKS := Vector2i(4, 5)           # 16 m x 20 m
const WIDTH := CHUNKS.x * 16 + 2         # samples across
const LENGTH := CHUNKS.y * 16 + 2
const ROW := WIDTH * LENGTH              # samples in one layer
const SLAB := 16                         # layers in a slab
const SLAB_METRES := SLAB * VOXEL
const CORNER := Vector2(-8, -10)         # x, z of the first chunk corner
const EDGE := 5                          # samples at the sides that can't be dug
const BOTTOM := int(-Geology.CRUST_DEPTH / VOXEL)  # the lowest layer that can be dug
const FOOTING := 1.25                    # depth kept solid under scenery
const BLEND := 0.7                       # softens the ridges between scoops
const VIEW := 12                         # slabs shown above and below the player
## Re-centring moves the scene by a multiple of this. The ground texture repeats
## exactly every 400 m, so the walls don't change when it happens.
const RECENTRE_SLABS := 100
const RECENTRE_BEYOND := 300.0           # metres from the origin

var is_generated := false
var worn := false  # the last scoop changed the ground, even if nothing came loose yet
var base := 0

var _slabs := {}     # slab -> its samples, one byte each: 128 is the surface, above is solid
var _changed := {}   # slabs dug since they were last packed
var _packed := {}    # slab -> compressed samples, for everything ever dug
var _shown := {}     # slabs with meshes
var _waiting := {}   # slab -> chunks whose first mesh isn't ready
var _nodes := {}     # chunk -> MeshInstance3D
var _dirty := {}
var _tasks := {}
var _focus := 0      # slab the player is in
var _surface: ShaderMaterial
var _ore := FastNoiseLite.new()
var _footings := PackedByteArray()  # 1 where scenery stands on that column
var _tints := PackedColorArray([Color(0, 0, 0, 0)])
var _values := PackedFloat32Array()  # byte -> density
var _lawn := Node3D.new()


func _ready() -> void:
	_ore.seed = 21
	_ore.frequency = 0.28
	_ore.fractal_type = FastNoiseLite.FRACTAL_NONE
	Geology.prepare()
	Obstacles.prepare()
	for ore: String in Geology.ore_names:
		_tints.append(Gear.color(ore))
	for i in 256:
		_values.append(maxf(-1.0, (i - 128) / 127.0))
	_footings.resize(ROW)
	for z in LENGTH:
		for x in WIDTH:
			_footings[x + WIDTH * z] = 1 if Yard.is_occupied(_x(x), _z(z), 0.3) else 0
	_surface = _make_surface()
	add_child(_lawn)
	_build_surroundings()


func _process(_delta: float) -> void:
	_update_shown()
	for key: Vector3i in _dirty.keys():
		if not _tasks.has(key):
			_dirty.erase(key)
			_start_remesh(key)
	if not is_generated and _waiting.is_empty() and _shown.has(-1 if _focus > -1 else _focus):
		is_generated = true
		generated.emit()


func _exit_tree() -> void:
	for id: int in _tasks.values():
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()


## Keeps the ground around this height loaded. Returns false while it isn't ready yet.
func follow(y: float) -> bool:
	_focus = floori(y / SLAB_METRES) + base
	for slab in range(_focus - 2, _focus + 2):
		if slab < 0 and (not _shown.has(slab) or _waiting.has(slab)):
			return false
	return is_generated


## Metres below the lawn for a scene height.
func depth_of(y: float) -> float:
	return -(y + base * SLAB_METRES)


## Re-centres the scene if this height is too far out. Returns how far everything moved.
func recentre(y: float) -> float:
	if absf(y) < RECENTRE_BEYOND:
		return 0.0
	var steps := roundi(y / (RECENTRE_SLABS * SLAB_METRES)) * RECENTRE_SLABS
	set_base(base + steps)
	return -steps * SLAB_METRES


## Re-centres for a depth. Returns the scene height of that depth.
func go_to_depth(depth: float) -> float:
	set_base(roundi(-depth / (RECENTRE_SLABS * SLAB_METRES)) * RECENTRE_SLABS)
	return -depth - base * SLAB_METRES


func set_base(to: int) -> void:
	if to == base:
		return
	base = to
	for key: Vector3i in _nodes:
		_nodes[key].position = _chunk_position(key)
	_lawn.position.y = -base * SLAB_METRES
	_surface.set_shader_parameter("depth_offset", -base * SLAB_METRES)
	recentred.emit()


## Draws the circle that shows what the next scoop takes. A radius of 0 hides it.
func show_circle(center: Vector3, radius: float) -> void:
	_surface.set_shader_parameter("dig_center", center)
	_surface.set_shader_parameter("dig_radius", radius)


func show_lawn(on: bool) -> void:
	_lawn.visible = on


## Removes a ball of ground. Returns the volume dug per material name, in m3.
## Hard rock only wears away by "strength"; dolerite doesn't give at all.
func dig(center: Vector3, radius: float, strength := 2.0) -> Dictionary:
	worn = false
	var p := Vector3(center.x - CORNER.x, center.y, center.z - CORNER.y) / VOXEL + Vector3(1, 0, 1)
	var r := radius / VOXEL
	var shift := base * SLAB
	var lo := Vector3i((p - Vector3.ONE * (r + 1.0)).floor()).max(Vector3i(EDGE, BOTTOM - shift, EDGE))
	var hi := Vector3i((p + Vector3.ONE * (r + 1.0)).ceil()).min(Vector3i(WIDTH - EDGE - 1, 7 - shift, LENGTH - EDGE - 1))
	var removed := {}
	var plain := {}  # layer of the crust -> volume without ore
	var reach := (r + 1.0) * (r + 1.0)
	for y in range(lo.y, hi.y + 1):
		var layer := y + shift
		var ground := Geology.layer_index(-layer * VOXEL)
		var sheet := Obstacles.sheet_at(-layer * VOXEL)
		var slab := floori(layer / float(SLAB))
		var bytes := _samples(slab)
		var touched := false
		var shallow := layer * VOXEL > -FOOTING
		for z in range(lo.z, hi.z + 1):
			var row := _index(0, layer, z)
			# Only look along the part of this row that is inside the ball.
			var left := reach - (p.y - y) * (p.y - y) - (p.z - z) * (p.z - z)
			if left <= 0.0:
				continue
			var half := sqrt(left)
			for x in range(maxi(lo.x, ceili(p.x - half)), mini(hi.x, floori(p.x + half)) + 1):
				if bytes[row + x] <= 1:
					continue
				if shallow and _footings[x + WIDTH * z] == 1:
					continue
				var old := _values[bytes[row + x]]
				var ball := p.distance_to(Vector3(x, y, z)) - r
				var h := maxf(BLEND - absf(old - ball), 0.0) / BLEND
				var byte := roundi(clampf(minf(old, ball) - h * h * BLEND * 0.25, -1.0, 1.0) * 127.0) + 128
				if byte >= bytes[row + x]:
					continue
				var obstacle := Obstacles.at(_ore, sheet, _x(x), layer * VOXEL, _z(z))
				if obstacle >= Obstacles.SOLID:
					continue
				if obstacle == Obstacles.HARD:
					byte = maxi(byte, roundi(maxf(old - strength, -1.0) * 127.0) + 128)
				bytes[row + x] = byte
				touched = true
				var amount := clampf(old + 0.5, 0.0, 1.0) - clampf(_values[byte] + 0.5, 0.0, 1.0)
				if amount > 0.0:
					var volume := amount * VOXEL * VOXEL * VOXEL
					if obstacle == Obstacles.HARD:
						removed["Quartz"] = removed.get("Quartz", 0.0) + volume
						continue
					var vein := Geology.vein_at(_ore, ground, _x(x), layer * VOXEL, _z(z))
					if vein >= 0:
						var ore := Geology.ore_names[vein]
						removed[ore] = removed.get(ore, 0.0) + volume * Geology.ORE_SHARE
						volume *= 1.0 - Geology.ORE_SHARE
					plain[ground] = plain.get(ground, 0.0) + volume
		if touched:
			_slabs[slab] = bytes
			_changed[slab] = true
			worn = true
	for ground: int in plain:
		Geology.split(ground, plain[ground], removed)
	if worn:
		_mark_dirty(lo + Vector3i(0, shift, 0), hi + Vector3i(0, shift, 0))
	return removed


## Everything that has been dug, for the save file.
func to_save() -> Dictionary:
	for slab: int in _changed.keys():
		_pack(slab)
	return _packed.duplicate()


## Puts back saved ground. Call before the first frame. Returns false if it isn't usable.
func restore(saved: Dictionary) -> bool:
	for slab: Variant in saved:
		if not slab is int or not saved[slab] is PackedByteArray:
			return false
	_packed = saved.duplicate()
	return true


## Converts ground from saves made when the yard was only 14 m deep.
func restore_old(bytes: PackedByteArray) -> bool:
	const LAYERS := 66
	const LAWN := 57  # the layer that was at ground level
	if bytes.size() != ROW * LAYERS * 4:
		return false
	var old := bytes.to_float32_array()
	for slab in range(-4, 1):
		var now := _samples(slab)
		var fresh := now.duplicate()
		for y in SLAB:
			var from := slab * SLAB + y + LAWN
			if from < 0 or from >= LAYERS:
				continue
			for i in ROW:
				now[y * ROW + i] = roundi(clampf(old[from * ROW + i], -1.0, 1.0) * 127.0) + 128
		if now != fresh:
			_slabs[slab] = now
			_changed[slab] = true
	return true


## What is in the way at a point: 0 for ordinary ground, or see Obstacles.
func obstacle_at(at: Vector3) -> int:
	var y := at.y + base * SLAB_METRES
	return Obstacles.at(_ore, Obstacles.sheet_at(-y), at.x, y, at.z)


func is_solid(at: Vector3) -> bool:
	var x := roundi((at.x - CORNER.x) / VOXEL) + 1
	var z := roundi((at.z - CORNER.y) / VOXEL) + 1
	var layer := roundi(at.y / VOXEL) + base * SLAB
	if x < 0 or z < 0 or x >= WIDTH or z >= LENGTH or layer > 7:
		return false
	return _samples(floori(layer / float(SLAB)))[_index(x, layer, z)] > 128


## Smoothly interpolated density at any point (solid above 0).
func density_at(at: Vector3) -> float:
	var p := Vector3(at.x - CORNER.x, at.y, at.z - CORNER.y) / VOXEL + Vector3(1, 0, 1)
	var c := Vector3i(p.floor())
	c.x = clampi(c.x, 0, WIDTH - 2)
	c.z = clampi(c.z, 0, LENGTH - 2)
	var f := p - Vector3(c)
	var layer := c.y + base * SLAB
	return lerpf(_flat_density(layer, c.x, c.z, f.x, f.z), _flat_density(layer + 1, c.x, c.z, f.x, f.z), f.y)


func _flat_density(layer: int, x: int, z: int, fx: float, fz: float) -> float:
	var bytes := _samples(floori(layer / float(SLAB)))
	var i := _index(x, layer, z)
	return lerpf(lerpf(_values[bytes[i]], _values[bytes[i + 1]], fx),
		lerpf(_values[bytes[i + WIDTH]], _values[bytes[i + WIDTH + 1]], fx), fz)


static func _x(sample: int) -> float:
	return (sample - 1) * VOXEL + CORNER.x


static func _z(sample: int) -> float:
	return (sample - 1) * VOXEL + CORNER.y


## Where a sample sits in its slab.
static func _index(x: int, layer: int, z: int) -> int:
	return x + WIDTH * z + ROW * posmod(layer, SLAB)


## A slab's samples: dug ground if there is any, otherwise untouched ground.
func _samples(slab: int) -> PackedByteArray:
	if _slabs.has(slab):
		return _slabs[slab]
	var bytes := PackedByteArray()
	if _packed.has(slab):
		bytes = _packed[slab].decompress(ROW * SLAB, FileAccess.COMPRESSION_ZSTD)
	if bytes.size() != ROW * SLAB:
		bytes = PackedByteArray()
		bytes.resize(ROW * SLAB)
		bytes.fill(255 if slab < 0 else 1)
		if slab == 0:
			for i in ROW:
				bytes[i] = 128
	_slabs[slab] = bytes
	return bytes


func _pack(slab: int) -> void:
	_packed[slab] = _slabs[slab].compress(FileAccess.COMPRESSION_ZSTD)
	_changed.erase(slab)


func _is_dug(slab: int) -> bool:
	return _packed.has(slab) or _changed.has(slab)


## Shows slabs near the player, nearest first, and lets go of the rest.
func _update_shown() -> void:
	for i in VIEW * 2 + 1:
		var slab := _focus + (i + 1) / 2 * (1 if i % 2 == 1 else -1)
		if slab >= 0 or _shown.has(slab):
			continue
		_shown[slab] = true
		# Untouched ground below the lawn has no surface to draw.
		if slab == -1 or _is_dug(slab - 1) or _is_dug(slab) or _is_dug(slab + 1):
			var keys := {}
			for z in CHUNKS.y:
				for x in CHUNKS.x:
					keys[Vector3i(x, slab, z)] = true
			_waiting[slab] = keys
			_dirty.merge(keys)
	for slab: int in _shown.keys():
		if absi(slab - _focus) > VIEW + 2:
			_shown.erase(slab)
			_waiting.erase(slab)
			for z in CHUNKS.y:
				for x in CHUNKS.x:
					_dirty.erase(Vector3i(x, slab, z))
					_remove_node(Vector3i(x, slab, z))
	for slab: int in _slabs.keys():
		if absi(slab - _focus) > VIEW + 4:
			if _changed.has(slab):
				_pack(slab)
			_slabs.erase(slab)


func _mark_dirty(lo: Vector3i, hi: Vector3i) -> void:
	# Across, sample 0 is one before the first chunk. Downwards, layer 0 starts a slab.
	var a := Vector3i(ceili((lo.x - 17) / 16.0), ceili((lo.y - 16) / 16.0), ceili((lo.z - 17) / 16.0)).max(Vector3i(0, lo.y, 0))
	var b := Vector3i(floori(hi.x / 16.0), floori((hi.y + 1) / 16.0), floori(hi.z / 16.0)).min(Vector3i(CHUNKS.x - 1, -1, CHUNKS.y - 1))
	for y in range(a.y, b.y + 1):
		if not _shown.has(y):
			continue
		for z in range(a.z, b.z + 1):
			for x in range(a.x, b.x + 1):
				_dirty[Vector3i(x, y, z)] = true


func _chunk_position(key: Vector3i) -> Vector3:
	return Vector3(CORNER.x + key.x * 4.0, (key.y - base) * SLAB_METRES, CORNER.y + key.z * 4.0)


func _start_remesh(key: Vector3i) -> void:
	# Copy this chunk's samples so digging can continue while a thread meshes it.
	var first := key.y * SLAB - 1
	var block := PackedByteArray()
	for y in Mesher.N:
		var bytes := _samples(floori((first + y) / float(SLAB)))
		for z in Mesher.N:
			var row := _index(key.x * 16, first + y, key.z * 16 + z)
			block.append_array(bytes.slice(row, row + Mesher.N))
	if block.count(255) == block.size():
		_finish_remesh(key, {})
		return
	_tasks[key] = WorkerThreadPool.add_task(func() -> void:
		var result := _build(key, first, block)
		_task_done.call_deferred(key, result))


## Runs on a worker thread, so it only reads things that never change.
func _build(key: Vector3i, first: int, block: PackedByteArray) -> Dictionary:
	var density := PackedFloat32Array()
	density.resize(block.size())
	var mats := PackedByteArray()
	mats.resize(block.size())
	var i := 0
	for y in Mesher.N:
		var height := (first + y) * VOXEL
		var ground := Geology.layer_index(-height)
		var sheet := Obstacles.sheet_at(-height)
		for z in Mesher.N:
			var wz := _z(key.z * 16 + z)
			for x in Mesher.N:
				density[i] = _values[block[i]]
				if block[i] > 128:
					var wx := _x(key.x * 16 + x)
					mats[i] = Obstacles.at(_ore, sheet, wx, height, wz)
					if mats[i] == 0:
						mats[i] = Geology.vein_at(_ore, ground, wx, height, wz) + 1
				i += 1
	return Mesher.build(density, mats, VOXEL, _tints)


func _task_done(key: Vector3i, result: Dictionary) -> void:
	if not _tasks.has(key):
		return
	WorkerThreadPool.wait_for_task_completion(_tasks[key])
	_tasks.erase(key)
	if _shown.has(key.y):
		_finish_remesh(key, result)


func _finish_remesh(key: Vector3i, result: Dictionary) -> void:
	if _waiting.has(key.y):
		_waiting[key.y].erase(key)
		if _waiting[key.y].is_empty():
			_waiting.erase(key.y)
	if result.is_empty():
		_remove_node(key)
		return
	var node: MeshInstance3D = _nodes.get(key)
	if node == null:
		node = MeshInstance3D.new()
		node.material_override = _surface
		node.position = _chunk_position(key)
		var body := StaticBody3D.new()
		body.add_child(CollisionShape3D.new())
		node.add_child(body)
		add_child(node)
		_nodes[key] = node
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result.arrays)
	node.mesh = mesh
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(result.faces)
	(node.get_child(0).get_child(0) as CollisionShape3D).shape = shape


func _remove_node(key: Vector3i) -> void:
	if _nodes.has(key):
		_nodes[key].queue_free()
		_nodes.erase(key)


func _make_surface() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ground.gdshader")
	mat.set_shader_parameter("lawn_map", preload("res://assets/lawn.png"))
	mat.set_shader_parameter("detail_map", preload("res://assets/soil_detail.png"))
	mat.set_shader_parameter("pebble_map", preload("res://assets/soil_pebbles.png"))
	var tops := PackedFloat32Array()
	var colors := PackedVector3Array()
	for layer: Dictionary in Geology.LAYERS.slice(Geology.FIRST_DEEP):
		tops.append(layer.top)
		var color := Color(layer.color).srgb_to_linear()
		colors.append(Vector3(color.r, color.g, color.b))
	mat.set_shader_parameter("deep_tops", tops)
	mat.set_shader_parameter("deep_colors", colors)
	return mat


## Plain lawn beyond the fence. Overlaps the undiggable rim and sits 1 cm lower.
func _build_surroundings() -> void:
	var grass := StandardMaterial3D.new()
	grass.albedo_texture = preload("res://assets/lawn.png")
	grass.uv1_triplanar = true
	grass.uv1_world_triplanar = true
	grass.uv1_scale = Vector3.ONE * 0.5
	grass.roughness = 1.0
	for side: Array in [
		[Vector3(0, 0, 19.6), Vector2(60, 20)], [Vector3(0, 0, -19.6), Vector2(60, 20)],
		[Vector3(18.75, 0, 0), Vector2(22, 19.2)], [Vector3(-18.75, 0, 0), Vector2(22, 19.2)],
	]:
		var plane := PlaneMesh.new()
		plane.size = side[1]
		plane.material = grass
		var mesh := MeshInstance3D.new()
		mesh.mesh = plane
		mesh.position = side[0] + Vector3.DOWN * 0.01
		_lawn.add_child(mesh)
