extends Node3D
## Military-base security simulation with patrol, visual detection, investigation,
## pursuit, search, alarm escalation and coordinated gate response.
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
const GUARD_STATES := ["PATROL", "INVESTIGATE", "CHALLENGE", "PURSUIT", "SEARCH", "RETURN"]
const DETECTION_RANGE := 43.0
const PURSUIT_RANGE := 72.0
var alert_level := 0.0
var alert_state := "SECURE"
var patrol_clock := 0.0
var guard_targets: Array[int] = []
var guard_speeds: Array[float] = [2.2,2.5,2.0,2.35]
var guard_states: Array[String] = []
var guard_suspicion: Array[float] = []
var guard_search_time: Array[float] = []
var guard_last_seen: Array[Vector3] = []
var guard_scan_phase: Array[float] = []
var guard_cover_targets: Array[Vector3] = []
var guard_cover_valid: Array[bool] = []
var cover_decisions := 0
var alarm_cooldown := 0.0
var squad_last_known_position := Vector3.INF
var squad_alert_timer := 0.0
var squad_radio_calls := 0
var guard_roles: Array[String] = ["LEAD_INTERCEPT", "LEFT_FLANK", "RIGHT_FLANK", "REAR_CONTAIN"]
var audit := {"guards":4,"patrols":4,"alert":"SECURE","barriers":2,"investigating":0,"pursuing":0,"visible_intruder":false,"squad_radio_calls":0,"coordinated_searches":0,"guard_roles":["LEAD_INTERCEPT","LEFT_FLANK","RIGHT_FLANK","REAR_CONTAIN"],"cover_decisions":0,"guards_in_cover":0}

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
		guard.set_meta("military_guard_role", guard_roles[i % guard_roles.size()])
		guard.position = patrol_points[i]
		guard.set_meta("military_patrol_guard", true)
		add_child(guard)
		var guard_asset_path := "res://Assets/WorldKit/Character_Military_Guard.glb"
		var guard_asset_scene := load(guard_asset_path) as PackedScene if ResourceLoader.exists(guard_asset_path) else null
		if guard_asset_scene != null:
			var authored_guard := guard_asset_scene.instantiate()
			authored_guard.name = "Authored_Military_Guard_Visual"
			authored_guard.scale = Vector3.ONE * 0.92
			guard.add_child(authored_guard)
			guard.set_meta("prototype_hero_asset", "Character_Military_Guard")
		else:
			var body := MeshInstance3D.new()
			var capsule := CapsuleMesh.new()
			capsule.radius = 0.34
			capsule.height = 1.72
			body.mesh = capsule
			var uniform := StandardMaterial3D.new()
			uniform.albedo_color = Color(0.16,0.25,0.18)
			uniform.roughness = 0.88
			body.material_override = uniform
			body.position.y = 0.94
			guard.add_child(body)
			var vest := MeshInstance3D.new()
			var vest_mesh := BoxMesh.new()
			vest_mesh.size = Vector3(0.62,0.58,0.28)
			vest.mesh = vest_mesh
			vest.position = Vector3(0.0,1.12,-0.02)
			var vest_mat := StandardMaterial3D.new()
			vest_mat.albedo_color = Color(0.075,0.105,0.08)
			vest_mat.roughness = 0.96
			vest.material_override = vest_mat
			guard.add_child(vest)
			var head := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.24
			sphere.height = 0.48
			head.mesh = sphere
			var skin := StandardMaterial3D.new()
			skin.albedo_color = Color(0.48,0.34,0.25)
			head.material_override = skin
			head.position.y = 1.94
			guard.add_child(head)
			var cap := MeshInstance3D.new()
			var cap_mesh := CylinderMesh.new()
			cap_mesh.top_radius = 0.25
			cap_mesh.bottom_radius = 0.27
			cap_mesh.height = 0.16
			cap.mesh = cap_mesh
			cap.position.y = 2.17
			cap.material_override = uniform
			guard.add_child(cap)
		guards.append(guard)
		guard_targets.append((i+2)%patrol_points.size())
		guard_states.append("PATROL")
		guard_suspicion.append(0.0)
		guard_search_time.append(0.0)
		guard_last_seen.append(guard.global_position)
		guard_scan_phase.append(float(i)*1.7)
		guard_cover_targets.append(Vector3.INF)
		guard_cover_valid.append(false)

func _build_searchlights() -> void:
	if get_parent() == null:
		return
	for tower in get_parent().find_children("*","Node3D",true,false):
		if tower.has_meta("military_guard_watchtower"):
			var light := SpotLight3D.new()
			light.name = "Military_Patrol_Searchlight"
			light.position = Vector3(0.0,12.0,0.0)
			light.rotation_degrees.x = -55.0
			light.light_color = Color(0.78,0.86,0.72)
			light.light_energy = 1.8
			light.spot_range = 65.0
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
	alarm_cooldown = maxf(0.0, alarm_cooldown-delta)
	var intruder := _get_player_position()
	var visible := intruder != Vector3.INF and _can_detect_intruder(intruder)
	if visible:
		squad_last_known_position = intruder
		squad_alert_timer = 12.0
	else:
		squad_alert_timer = maxf(0.0, squad_alert_timer - delta)
	var inside := intruder != Vector3.INF and absf(to_local(intruder).x) < 76.0 and absf(to_local(intruder).z) < 61.0
	var detected := false
	var investigating := 0
	var pursuing := 0
	var guards_in_cover := 0
	for i in range(guards.size()):
		var guard := guards[i]
		if not is_instance_valid(guard):
			continue
		var distance := guard.global_position.distance_to(intruder) if intruder != Vector3.INF else 999.0
		var guard_visible := intruder != Vector3.INF and distance < DETECTION_RANGE and _guard_can_see_intruder(guard, intruder)
		if guard_visible:
			var gain := (1.0-distance/DETECTION_RANGE) * (1.55 if distance < 18.0 else 0.92)
			if _is_player_sprinting_or_driving():
				gain *= 1.35
			guard_suspicion[i] = minf(1.0,guard_suspicion[i]+delta*gain)
			guard_last_seen[i] = intruder
			if guard_suspicion[i] > 0.28 and guard_states[i] == "PATROL":
				guard_states[i] = "INVESTIGATE"
			if guard_suspicion[i] > 0.62:
				guard_states[i] = "CHALLENGE"
			if guard_suspicion[i] > 0.72 and guard_suspicion[i] <= 0.88 and distance > 9.0 and not guard_states[i] in ["COVER_APPROACH", "COVER_HOLD"]:
				var cover_position := _find_cover_position(guard, intruder)
				if cover_position != Vector3.INF:
					guard_cover_targets[i] = cover_position
					guard_cover_valid[i] = true
					guard_states[i] = "COVER_APPROACH"
					cover_decisions += 1
			if guard_suspicion[i] > 0.88 or distance < 9.0:
				guard_states[i] = "PURSUIT"
			detected = true
		else:
			if visible and distance < PURSUIT_RANGE and squad_alert_timer > 0.0:
				guard_last_seen[i] = squad_last_known_position
				guard_suspicion[i] = maxf(guard_suspicion[i], 0.34)
				if guard_states[i] == "PATROL":
					guard_states[i] = "INVESTIGATE"
					squad_radio_calls += 1
			else:
				guard_suspicion[i] = maxf(0.0,guard_suspicion[i]-delta*0.035)
		_update_guard(i,delta,intruder,guard_visible)
		if guard_states[i] == "INVESTIGATE" or guard_states[i] == "CHALLENGE":
			investigating += 1
		elif guard_states[i] == "PURSUIT":
			pursuing += 1
		elif guard_states[i] == "COVER_APPROACH" or guard_states[i] == "COVER_HOLD":
			guards_in_cover += 1
	if detected:
		alert_level = minf(1.0,alert_level+delta*(0.30 if pursuing > 0 else 0.19))
	elif inside:
		alert_level = minf(0.72,alert_level+delta*0.035)
	else:
		alert_level = maxf(0.0,alert_level-delta*0.10)
	alert_state = "ALERT" if alert_level > 0.55 else ("CAUTION" if alert_level > 0.12 else "SECURE")
	var active := alert_level > 0.55
	for i in range(alarm_beacons.size()):
		if is_instance_valid(alarm_beacons[i]):
			alarm_beacons[i].light_energy = (2.5 if active else 0.0)*(0.5+0.5*sin(patrol_clock*5.0+float(i)))
	for i in range(barrier_arms.size()):
		if is_instance_valid(barrier_arms[i]):
			var target_angle := -68.0 if active else 0.0
			barrier_arms[i].rotation.z = lerp_angle(barrier_arms[i].rotation.z,deg_to_rad(target_angle),minf(1.0,delta*2.0))
	for i in range(searchlights.size()):
		if is_instance_valid(searchlights[i]):
			var target := intruder if visible else searchlights[i].global_position + Vector3(sin(patrol_clock*0.22+float(i)*1.57)*18.0,-7.0,-35.0)
			if visible:
				searchlights[i].look_at(target,Vector3.UP)
			else:
				searchlights[i].rotation.y = sin(patrol_clock*0.22+float(i)*1.57)*0.8
	var coordinated_searches := 0
	for state in guard_states:
		if state == "SEARCH":
			coordinated_searches += 1
	audit = {"guards":guards.size(),"patrols":guards.size(),"alert":alert_state,"alert_level":alert_level,"barriers":barrier_arms.size(),"investigating":investigating,"pursuing":pursuing,"visible_intruder":visible,"squad_radio_calls":squad_radio_calls,"coordinated_searches":coordinated_searches,"guard_roles":guard_roles.duplicate(),"cover_decisions":cover_decisions,"guards_in_cover":guards_in_cover,"authored_guard_assets":_count_authored_guard_assets()}

func _update_guard(index: int, delta: float, intruder: Vector3, visible: bool) -> void:
	var guard := guards[index]
	var state := guard_states[index]
	var target := patrol_points[guard_targets[index]]
	var speed := guard_speeds[index]
	if state == "INVESTIGATE":
		# Squad members approach the last known position from separate sectors.
		target = guard_last_seen[index] + _squad_offset(index, 4.5)
		speed *= 1.15
		if guard.global_position.distance_to(target) < 3.0:
			guard_states[index] = "CHALLENGE"
			guard_search_time[index] = 4.0
	elif state == "COVER_APPROACH":
		target = guard_cover_targets[index] if guard_cover_valid[index] else guard_last_seen[index]
		speed *= 1.18
		if guard.global_position.distance_to(target) < 1.6:
			guard_states[index] = "COVER_HOLD"
			guard_search_time[index] = 7.0
	elif state == "COVER_HOLD":
		target = guard_cover_targets[index] if guard_cover_valid[index] else guard_last_seen[index]
		guard_search_time[index] = maxf(0.0, guard_search_time[index] - delta)
		if visible and intruder != Vector3.INF:
			guard.look_at(Vector3(intruder.x, guard.global_position.y, intruder.z), Vector3.UP)
		if guard_search_time[index] <= 0.0 and not visible:
			guard_states[index] = "SEARCH"
			guard_search_time[index] = 8.0
	elif state == "CHALLENGE":
		target = guard_last_seen[index]
		guard_search_time[index] = maxf(0.0,guard_search_time[index]-delta)
		if visible and intruder != Vector3.INF:
			guard.look_at(Vector3(intruder.x,guard.global_position.y,intruder.z),Vector3.UP)
		if guard_search_time[index] <= 0.0 and guard_suspicion[index] < 0.25:
			guard_states[index] = "RETURN"
	elif state == "PURSUIT":
		# The lead guard intercepts; flank and containment roles offset their approach.
		target = intruder + _squad_offset(index, 3.2) if visible else guard_last_seen[index] + _squad_offset(index, 3.2)
		speed *= 1.8
		if visible and intruder != Vector3.INF:
			guard_last_seen[index] = intruder
		if guard.global_position.distance_to(target) < 3.5:
			guard_states[index] = "CHALLENGE"
			guard_search_time[index] = 6.0
		elif not visible:
			guard_states[index] = "SEARCH"
			guard_search_time[index] = 8.0
	elif state == "SEARCH":
		guard_search_time[index] = maxf(0.0,guard_search_time[index]-delta)
		var phase := patrol_clock*0.8+guard_scan_phase[index]
		target = guard_last_seen[index]+Vector3(cos(phase)*5.0,0.0,sin(phase)*5.0)
		speed *= 0.75
		if visible:
			guard_states[index] = "PURSUIT"
		elif guard_search_time[index] <= 0.0:
			guard_states[index] = "RETURN"
	elif state == "RETURN":
		target = patrol_points[guard_targets[index]]
		speed *= 1.2
		if guard.global_position.distance_to(target) < 2.0:
			guard_states[index] = "PATROL"
			guard_suspicion[index] = 0.0
	else:
		if guard.global_position.distance_to(target) < 1.6:
			guard_targets[index] = (guard_targets[index]+1)%patrol_points.size()
			target = patrol_points[guard_targets[index]]
	var movement := target-guard.position
	movement.y = 0.0
	if movement.length_squared() > 0.08 and state != "CHALLENGE":
		guard.position += movement.normalized()*speed*delta
		guard.look_at(guard.global_position+Vector3(movement.x,0.0,movement.z),Vector3.UP)

func _can_detect_intruder(position: Vector3) -> bool:
	for guard in guards:
		if is_instance_valid(guard) and _guard_can_see_intruder(guard, position):
			return true
	return false


func _guard_can_see_intruder(guard: Node3D, position: Vector3) -> bool:
	if not is_instance_valid(guard) or guard.global_position.distance_to(position) > DETECTION_RANGE:
		return false
	var direction := position - guard.global_position
	direction.y = 0.0
	if direction.length_squared() < 0.01:
		return true
	var facing := -guard.global_transform.basis.z
	facing.y = 0.0
	if facing.normalized().dot(direction.normalized()) < -0.15:
		return false
	var world := guard.get_world_3d()
	if world == null:
		return true
	var from := guard.global_position + Vector3.UP * 1.55
	var to := position + Vector3.UP * 0.9
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	var hit := world.direct_space_state.intersect_ray(query)
	return hit.is_empty() or (hit.get("collider") is Node and (hit["collider"] as Node).get_parent() == world_root)


func _find_cover_position(guard: Node3D, threat_position: Vector3) -> Vector3:
	var world := guard.get_world_3d()
	if world == null:
		return Vector3.INF
	var away := guard.global_position - threat_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		return Vector3.INF
	away = away.normalized()
	var side := Vector3(-away.z, 0.0, away.x)
	var candidates: Array[Vector3] = [
		guard.global_position + away * 3.5 + side * 2.8,
		guard.global_position + away * 3.5 - side * 2.8,
		guard.global_position + away * 5.5 + side * 4.0,
		guard.global_position + away * 5.5 - side * 4.0
	]
	var excluded: Array[RID] = []
	var player_node: Variant = world_root.get("player") if is_instance_valid(world_root) else null
	if player_node is CollisionObject3D:
		excluded.append((player_node as CollisionObject3D).get_rid())
	var vehicle_node: Variant = world_root.get("car") if is_instance_valid(world_root) else null
	if vehicle_node is CollisionObject3D:
		excluded.append((vehicle_node as CollisionObject3D).get_rid())
	for candidate in candidates:
		var from := candidate + Vector3.UP * 1.35
		var to := threat_position + Vector3.UP * 1.1
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = excluded
		query.collide_with_areas = false
		var hit := world.direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_position: Vector3 = hit.get("position", from)
			if from.distance_to(hit_position) > 1.15:
				return candidate
	return Vector3.INF


func _squad_offset(index: int, radius: float) -> Vector3:
	# Give each assigned role a deliberate approach sector instead of placing
	# every guard on a generic radial ring around the last-known position.
	var safe_radius := maxf(1.0, radius)
	match guard_roles[clampi(index, 0, guard_roles.size() - 1)]:
		"LEAD_INTERCEPT":
			return Vector3(0.0, 0.0, -safe_radius * 0.55)
		"LEFT_FLANK":
			return Vector3(-safe_radius, 0.0, -safe_radius * 0.20)
		"RIGHT_FLANK":
			return Vector3(safe_radius, 0.0, -safe_radius * 0.20)
		"REAR_CONTAIN":
			return Vector3(0.0, 0.0, safe_radius * 1.25)
		_:
			return Vector3.ZERO

func _get_player_position() -> Vector3:
	if not is_instance_valid(world_root):
		return Vector3.INF
	var vehicle_node: Variant = world_root.get("car")
	if vehicle_node is Node3D and is_instance_valid(vehicle_node) and bool(world_root.get("driving")):
		return (vehicle_node as Node3D).global_position
	var player_node: Variant = world_root.get("player")
	if player_node is Node3D and is_instance_valid(player_node):
		return (player_node as Node3D).global_position
	return Vector3.INF

func _is_player_sprinting_or_driving() -> bool:
	if not is_instance_valid(world_root):
		return false
	return bool(world_root.get("driving")) or float(world_root.get("speed")) > 5.0

func get_security_audit() -> Dictionary:
	return audit.duplicate(true)


func _count_authored_guard_assets() -> int:
	var count := 0
	for guard in guards:
		if is_instance_valid(guard) and guard.has_meta("prototype_hero_asset"):
			count += 1
	return count
