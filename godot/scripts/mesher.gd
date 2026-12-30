class_name Mesher
extends RefCounted
## Turns one block of voxel samples into a smooth mesh ("surface nets").
## Pure function of its inputs, so it is safe to run on a worker thread.

const CELLS := 16           # cells per chunk side
const N := CELLS + 2        # samples per block side (one extra on each end)
const M := CELLS + 1        # cells per block side
const EDGES := [0, 1, 2, 3, 4, 5, 6, 7, 0, 2, 1, 3, 4, 6, 5, 7, 0, 4, 1, 5, 2, 6, 3, 7]


## Density above 0 is solid. Corner bits are x=1, y=2, z=4.
## Returns an empty Dictionary if the chunk has no surface.
static func build(d: PackedFloat32Array, mats: PackedByteArray, voxel: float, colors: PackedColorArray) -> Dictionary:
	const SY := N * N
	const SZ := N
	var offs := PackedInt32Array([0, 1, SY, SY + 1, SZ, SZ + 1, SY + SZ, SY + SZ + 1])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var cols := PackedColorArray()
	var hard := PackedVector2Array()  # share of quartzite and of dolerite
	var glow := PackedVector2Array()  # how near the gap in the dolerite is
	var indices := PackedInt32Array()
	var ids := PackedInt32Array()
	ids.resize(M * M * M)
	var c := PackedFloat32Array()
	c.resize(8)

	for y in M:
		for z in M:
			for x in M:
				var i := x + z * SZ + y * SY
				var mask := 0
				for k in 8:
					c[k] = d[i + offs[k]]
					if c[k] > 0.0:
						mask |= 1 << k
				if mask == 0 or mask == 255:
					continue
				var p := Vector3.ZERO
				var hits := 0
				for e in range(0, 24, 2):
					var a: int = EDGES[e]
					var b: int = EDGES[e + 1]
					if (c[a] > 0.0) == (c[b] > 0.0):
						continue
					var pa := Vector3(a & 1, (a >> 1) & 1, a >> 2)
					var pb := Vector3(b & 1, (b >> 1) & 1, b >> 2)
					p += pa.lerp(pb, c[a] / (c[a] - c[b]))
					hits += 1
				p /= hits
				var normal := -Vector3(
					c[1] + c[3] + c[5] + c[7] - c[0] - c[2] - c[4] - c[6],
					c[2] + c[3] + c[6] + c[7] - c[0] - c[1] - c[4] - c[5],
					c[4] + c[5] + c[6] + c[7] - c[0] - c[1] - c[2] - c[3])
				var col := Color(0, 0, 0, 0)  # premultiplied mineral tint, alpha = share of mineral
				var tough := Vector2.ZERO
				var near := 0.0
				var solid := 0
				for k in 8:
					if c[k] > 0.0:
						var m := mats[i + offs[k]]
						if m < Obstacles.HARD:
							col += colors[m]
						elif m < Obstacles.SOLID:
							tough.x += 1.0
						else:
							tough.y += 1.0
							near = maxf(near, (m - Obstacles.SOLID) / 100.0)
						solid += 1
				col /= solid
				ids[x + z * M + y * M * M] = verts.size()
				verts.append((Vector3(x - 1, y - 1, z - 1) + p) * voxel)
				normals.append(normal.normalized() if normal.length_squared() > 1e-9 else Vector3.UP)
				cols.append(col)
				hard.append(tough / solid)
				glow.append(Vector2(near, 0.0))

	if verts.is_empty():
		return {}

	# A quad for every sample-to-sample edge that crosses the surface.
	const CX := 1
	const CZ := M
	const CY := M * M
	for y in range(1, M):
		for z in range(1, M):
			for x in range(1, M):
				var i := x + z * SZ + y * SY
				var v := x + z * CZ + y * CY
				var here := d[i] > 0.0
				if here != (d[i + 1] > 0.0):
					_quad(indices, ids[v - CY - CZ], ids[v - CZ], ids[v], ids[v - CY], here)
				if here != (d[i + SY] > 0.0):
					_quad(indices, ids[v - CZ - CX], ids[v - CX], ids[v], ids[v - CZ], here)
				if here != (d[i + SZ] > 0.0):
					_quad(indices, ids[v - CX - CY], ids[v - CY], ids[v], ids[v - CX], here)

	if indices.is_empty():
		return {}
	var faces := PackedVector3Array()
	faces.resize(indices.size())
	for j in indices.size():
		faces[j] = verts[indices[j]]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_TEX_UV] = hard
	arrays[Mesh.ARRAY_TEX_UV2] = glow
	arrays[Mesh.ARRAY_INDEX] = indices
	return {"arrays": arrays, "faces": faces}


## Godot's front faces are clockwise, so flip depending on which side is solid.
static func _quad(out: PackedInt32Array, a: int, b: int, c: int, d: int, flip: bool) -> void:
	if flip:
		out.append_array(PackedInt32Array([a, c, b, a, d, c]))
	else:
		out.append_array(PackedInt32Array([a, b, c, a, c, d]))
