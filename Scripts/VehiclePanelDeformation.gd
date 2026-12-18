extends RefCounted
class_name VehiclePanelDeformation
## Localized runtime vertex dents for low-frequency collision events.
## Only exterior body/panel meshes are processed; collision proxies remain stable.

const PANEL_NAME_HINTS := ["body", "panel", "hood", "door", "bumper", "fender", "roof", "quarter"]


static func deform_meshes(root: Node3D, world_point: Vector3, world_normal: Vector3, impact_speed: float, radius: float = 0.9) -> Dictionary:
	if not is_instance_valid(root) or impact_speed < 2.0 or radius <= 0.0:
		return {"meshes": 0, "vertices": 0}
	var changed_meshes := 0
	var changed_vertices := 0
	var candidates := root.find_children("*", "MeshInstance3D", true, false)
	for candidate in candidates:
		var mesh_instance := candidate as MeshInstance3D
		var normalized_name := String(mesh_instance.name).to_lower()
		var is_panel := false
		for hint in PANEL_NAME_HINTS:
			if normalized_name.contains(hint):
				is_panel = true
				break
		if not is_panel or mesh_instance.mesh == null:
			continue
		var source_mesh: ArrayMesh
		if mesh_instance.mesh is ArrayMesh:
			source_mesh = (mesh_instance.mesh as ArrayMesh).duplicate() as ArrayMesh
		elif mesh_instance.mesh is PrimitiveMesh:
			var primitive := mesh_instance.mesh as PrimitiveMesh
			source_mesh = ArrayMesh.new()
			source_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, primitive.get_mesh_arrays())
			if primitive.material != null:
				source_mesh.surface_set_material(0, primitive.material)
		else:
			continue
		var output_mesh := ArrayMesh.new()
		var mesh_vertices_changed := 0
		var local_point := mesh_instance.to_local(world_point)
		var local_direction := (mesh_instance.global_basis.inverse() * world_normal).normalized()
		if local_direction.length_squared() < 0.01:
			local_direction = Vector3(0.0, 0.0, 1.0)
		var maximum_depth := clampf((impact_speed - 1.5) * 0.009, 0.025, 0.24)
		for surface_index in range(source_mesh.get_surface_count()):
			if source_mesh.surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var tool := MeshDataTool.new()
			if tool.create_from_surface(source_mesh, surface_index) != OK:
				continue
			for vertex_index in range(tool.get_vertex_count()):
				var vertex := tool.get_vertex(vertex_index)
				var distance := vertex.distance_to(local_point)
				if distance >= radius:
					continue
				var falloff := pow(1.0 - distance / radius, 2.0)
				tool.set_vertex(vertex_index, vertex - local_direction * maximum_depth * falloff)
				mesh_vertices_changed += 1
			# Recalculate smooth normals after the dent so highlights follow the new panel shape.
			for vertex_index in range(tool.get_vertex_count()):
				tool.set_vertex_normal(vertex_index, Vector3.ZERO)
			for face_index in range(tool.get_face_count()):
				var a := tool.get_face_vertex(face_index, 0)
				var b := tool.get_face_vertex(face_index, 1)
				var c := tool.get_face_vertex(face_index, 2)
				var pa := tool.get_vertex(a)
				var pb := tool.get_vertex(b)
				var pc := tool.get_vertex(c)
				var face_normal := (pb - pa).cross(pc - pa).normalized()
				tool.set_vertex_normal(a, tool.get_vertex_normal(a) + face_normal)
				tool.set_vertex_normal(b, tool.get_vertex_normal(b) + face_normal)
				tool.set_vertex_normal(c, tool.get_vertex_normal(c) + face_normal)
			for vertex_index in range(tool.get_vertex_count()):
				var normal := tool.get_vertex_normal(vertex_index)
				if normal.length_squared() > 0.001:
					tool.set_vertex_normal(vertex_index, normal.normalized())
			var material := source_mesh.surface_get_material(surface_index)
			if tool.commit_to_surface(output_mesh) == OK:
				output_mesh.surface_set_material(output_mesh.get_surface_count() - 1, material)
		if mesh_vertices_changed > 0 and output_mesh.get_surface_count() > 0:
			mesh_instance.mesh = output_mesh
			changed_meshes += 1
			changed_vertices += mesh_vertices_changed
	return {"meshes": changed_meshes, "vertices": changed_vertices}
