extends Node3D
class_name ApexZipline

## Apex-style Zipline (supports horizontal, sloped, and vertical shafts)
## Players press E (interact) within interact_radius to attach, zip along the cable,
## and trigger Zipline Superjumps / Elite Jumps / Mantle Jumps.

@export var start_offset: Vector3 = Vector3.ZERO
@export var end_offset: Vector3 = Vector3(0.0, 10.0, 0.0)
@export var interact_radius: float = 2.4
@export var cable_radius: float = 0.045
@export var cable_color: Color = Color(1.0, 0.78, 0.22, 1.0)


func _ready() -> void:
	add_to_group("apex_ziplines")
	_build_visuals()


func get_world_start() -> Vector3:
	return to_global(start_offset)


func get_world_end() -> Vector3:
	return to_global(end_offset)


func get_length() -> float:
	return maxf(get_world_start().distance_to(get_world_end()), 0.1)


func get_direction() -> Vector3:
	return (get_world_end() - get_world_start()).normalized()


func is_vertical() -> bool:
	return absf(get_direction().y) > 0.75


func get_closest_t(world_pos: Vector3) -> float:
	var a := get_world_start()
	var b := get_world_end()
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.0001:
		return 0.0
	return clampf((world_pos - a).dot(ab) / len_sq, 0.0, 1.0)


func get_point_at_t(t: float) -> Vector3:
	return get_world_start().lerp(get_world_end(), clampf(t, 0.0, 1.0))


func get_distance_to_point(world_pos: Vector3) -> float:
	var t := get_closest_t(world_pos)
	return world_pos.distance_to(get_point_at_t(t))


func _build_visuals() -> void:
	var a := start_offset
	var b := end_offset
	var diff := b - a
	var length := diff.length()
	if length < 0.1:
		return

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = cable_color
	cable_mat.emission_enabled = true
	cable_mat.emission = cable_color
	cable_mat.emission_energy_multiplier = 1.6
	cable_mat.roughness = 0.3

	var cable_mesh := CylinderMesh.new()
	cable_mesh.top_radius = cable_radius
	cable_mesh.bottom_radius = cable_radius
	cable_mesh.height = length
	cable_mesh.material = cable_mat

	var cable_inst := MeshInstance3D.new()
	cable_inst.name = "CableMesh"
	cable_inst.mesh = cable_mesh
	var mid := (a + b) * 0.5
	var dir := diff.normalized()
	var up_ref := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
	var x_axis := up_ref.cross(dir).normalized()
	var z_axis := dir.cross(x_axis).normalized()
	# CylinderMesh is aligned along local Y axis
	cable_inst.transform = Transform3D(Basis(x_axis, dir, z_axis), mid)
	add_child(cable_inst)

	# Anchor spheres at both ends
	var anchor_mat := StandardMaterial3D.new()
	anchor_mat.albedo_color = Color(0.22, 0.25, 0.30, 1.0)
	anchor_mat.metallic = 0.6
	anchor_mat.roughness = 0.35

	var sphere := SphereMesh.new()
	sphere.radius = 0.16
	sphere.height = 0.32
	sphere.material = anchor_mat

	for pt in [a, b]:
		var anchor := MeshInstance3D.new()
		anchor.mesh = sphere
		anchor.position = pt
		add_child(anchor)
