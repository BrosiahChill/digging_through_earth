class_name Yard
extends Node3D
## Collision for the scenery, and the ground under it that must stay put.

const HALF_SIZE := Vector2(7.7, 8.7)  # the fence

## x, z, width, depth of everything that stands on the lawn, then its height.
const OBSTACLES := [
	[Rect2(-5.82, -7.02, 3.84, 3.47), 3.0],    # shed
	[Rect2(-6.75, -4.48, 0.75, 0.76), 1.0],    # rain barrel
	[Rect2(5.5, -3.02, 2.5, 9.44), 3.0],       # house
	[Rect2(4.06, 0.67, 1.65, 3.65), 3.0],      # porch
	[Rect2(-4.55, -3.2, 1.8, 0.7), 1.3],       # workbench
	[Rect2(2.69, -6.67, 0.46, 0.46), 3.0], [Rect2(-6.93, 5.72, 0.43, 0.43), 3.0],  # trees
	[Rect2(-1.65, -8.69, 4.0, 1.1), 0.7], [Rect2(-7.72, -2.46, 1.1, 4.67), 0.7], [Rect2(0.63, 7.5, 4.43, 1.1), 0.7],  # beds
	[Rect2(-7.46, -8.01, 0.92, 0.82), 1.2], [Rect2(4.78, -8.41, 0.92, 0.82), 1.2], [Rect2(6.26, -7.95, 0.92, 0.82), 1.2],
	[Rect2(6.69, -6.53, 0.92, 0.82), 1.2], [Rect2(5.47, -4.62, 0.92, 0.82), 1.2], [Rect2(-7.62, 3.15, 0.92, 0.82), 1.2],
	[Rect2(6.57, 6.99, 0.92, 0.82), 1.2], [Rect2(-6.3, 7.59, 0.92, 0.82), 1.2], [Rect2(-4.82, 7.63, 0.92, 0.82), 1.2],
	[Rect2(-3.5, 7.63, 0.92, 0.82), 1.2],      # shrubs
]


func _ready() -> void:
	var body := StaticBody3D.new()
	add_child(body)
	for item: Array in OBSTACLES:
		var area: Rect2 = item[0]
		var box := BoxShape3D.new()
		box.size = Vector3(area.size.x, item[1], area.size.y)
		var center := area.get_center()
		_add_shape(body, box, Vector3(center.x, item[1] / 2.0, center.y))
	for side: Plane in [
		Plane(Vector3.LEFT, -HALF_SIZE.x), Plane(Vector3.RIGHT, -HALF_SIZE.x),
		Plane(Vector3.FORWARD, -HALF_SIZE.y), Plane(Vector3.BACK, -HALF_SIZE.y),
	]:
		var wall := WorldBoundaryShape3D.new()
		wall.plane = side
		_add_shape(body, wall, Vector3.ZERO)


## True where scenery stands (plus a margin), so the ground there can't be dug from the top.
static func is_occupied(x: float, z: float, margin: float) -> bool:
	if absf(z) > HALF_SIZE.y - 0.4 or absf(x) > HALF_SIZE.x - 0.4:
		return true
	for item: Array in OBSTACLES:
		if (item[0] as Rect2).grow(margin).has_point(Vector2(x, z)):
			return true
	return false


func _add_shape(body: StaticBody3D, shape: Shape3D, at: Vector3) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	body.add_child(node)
