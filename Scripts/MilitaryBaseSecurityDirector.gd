extends Node3D
## Military air-station security simulation: patrol routes, intrusion awareness,
## alert escalation, warning beacons and checkpoint barrier response.
var world_root: Node3D
var barrier_arms: Array[Node3D] = []
var guards: Array[Node3D] = []
var searchlights: Array[SpotLight3D] = []
var alarm_beacons: Array[OmniLight3D] = []
var patrol_points: Array[Vector3] = [
	Vector3(-48.0,0.0,-40.0), Vector3(0.0,0.0,-42.0),
	Vector3(48.0,0.0,-28.0), Vector3(52.0,0.0,34.0),
	Vector3(0.0,0.0,42.0), Vector3(-48.0,0.0,28.0)
]
var alert_level := 0.0
var alert_state := "SECURE"
var patrol_clock := 0.0
var alert_clock := 0.0
var guard_targets: Array[int] = []
var guard_speeds: Array[float] = [2.2,2.5,2.0,2.35]
var audit := {"guards":4,"patrols":4,"alert":"SECURE","barriers":2}

func setup(root: Node3D, arms: Array[Node3D]) -> void:
	world_root = root
	barrier_arms = arms
	_build_guards()
	_build_searchlights()
	set_process(true)

func _build_guards() -> void:
	for i in range(4):
		var guard := Node3D.new()
		guard.name = "Military_Patrol_Guard_%02d" % i
		guard.position = patrol_points[i]
		guard.set_meta("military_patrol_guard", true)
		add_child(guard)
		var body := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.42
		capsule.height = 1.75
		body.mesh = capsule
		var uniform := StandardMaterial3D.new()
		uniform.albedo_color = Color(0.22,0.30,0.23)
		uniform.roughness = 0.92
		body.material_override = uniform
		body.position.y = 0.95
		guard.add_child(body)
		var head := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.27
		sphere.height = 0.54
		head.mesh = sphere
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color(0.48,0.34,0.25)
		head.material_override = skin
		head.position.y = 2.0
		guard.add_child(head)
		var cap := MeshInstance3D.new()
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.27
		cap_mesh.bottom_radius = 0.3
		cap_mesh.height = 0.18
		cap.mesh = cap_mesh
		cap.position.y = 2.27
		cap.material_override = uniform
		guard.add_child(cap)
		guards.append(guard)
		guard_targets.append((i+2)%patrol_points.size())

func _build_searchlights() -> void:
	for tower in get_parent().find_children("*","Node3D",true,false):
		if tower.has_meta("military_guard_watchtower"):
			var light := SpotLight3D.new()
			light.name = "Military_Patrol_Searchlight"
			light.position = Vector3(0.0,12.0,0.0)
			light.rotation_degrees.x = -55.0
			light.light_color = Color(0.78,0.86,0.72)
			light.light_energy = 1.8
			light.spot_range = 55.0
			light.spot_angle = 38.0
			tower.add_child(light)
			searchlights.append(light)
			var beacon := OmniLight3D.new()
			beacon.name = "Military_Patrol_Alert_Beacon"
			beacon.position = Vector3(0.0,12.5,0.0)
			beacon.light_color = Color(1.0,0.12,0.06)
			beacon.light_energy = 0.0
			beacon.omni_range = 26.0
			tower.add_child(beacon)
			alarm_beacons.append(beacon)

func _process(delta: float) -> void:
	patrol_clock += delta
	for i in range(guards.size()):
		var guard := guards[i]
		if not is_instance_valid(guard): continue
		var target := patrol_points[guard_targets[i]]
		var local_delta := target - guard.position
		local_delta.y = 0.0
		if local_delta.length() < 1.4:
			guard_targets[i] = (guard_targets[i]+1)%patrol_points.size()
			target = patrol_points[guard_targets[i]]
			local_delta = target-guard.position
		if local_delta.length_squared() > 0.01:
			guard.position += local_delta.normalized()*guard_speeds[i]*delta
			guard.look_at(guard.global_position+Vector3(local_delta.x,0.0,local_delta.z),Vector3.UP)
	var intruder := _get_player_position()
	var inside := false
	if intruder != Vector3.INF:
		var local_intruder := to_local(intruder)
		inside = absf(local_intruder.x) < 76.0 and absf(local_intruder.z) < 61.0
	if inside:
		alert_level = minf(1.0,alert_level+delta*0.32)
	else:
		alert_level = maxf(0.0,alert_level-delta*0.12)
	alert_state = "ALERT" if alert_level > 0.55 else ("CAUTION" if alert_level > 0.12 else "SECURE")
	var active := alert_level > 0.55
	for i in range(alarm_beacons.size()):
		if is_instance_valid(alarm_beacons[i]):
			alarm_beacons[i].light_energy = (2.5 if active else 0.0) * (0.5+0.5*sin(patrol_clock*5.0+float(i)))
	for i in range(barrier_arms.size()):
		if is_instance_valid(barrier_arms[i]):
			var target_angle := -68.0 if active else 0.0
			barrier_arms[i].rotation.z = lerp_angle(barrier_arms[i].rotation.z,deg_to_rad(target_angle),delta*2.0)
	for i in range(searchlights.size()):
		if is_instance_valid(searchlights[i]):
			searchlights[i].rotation.y = sin(patrol_clock*0.22+float(i)*1.57)*0.8
	audit = {"guards":guards.size(),"patrols":guards.size(),"alert":alert_state,"alert_level":alert_level,"barriers":barrier_arms.size()}

func _get_player_position() -> Vector3:
	if not is_instance_valid(world_root): return Vector3.INF
	var player_node: Variant = world_root.get("player")
	if player_node is Node3D and is_instance_valid(player_node):
		return (player_node as Node3D).global_position
	var vehicle_node: Variant = world_root.get("car")
	if vehicle_node is Node3D and is_instance_valid(vehicle_node) and bool(world_root.get("driving")):
		return (vehicle_node as Node3D).global_position
	return Vector3.INF

func get_security_audit() -> Dictionary:
	return audit.duplicate(true)
