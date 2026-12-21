extends Node3D
## Lightweight ambient transport silhouettes for the expanded Dhaka mainland.
## These are world traffic/set-piece actors, not player-drivable vehicles yet.

var elapsed := 0.0
var train_root: Node3D
var aircraft_root: Node3D
var helicopter_root: Node3D
var boat_roots: Array[Node3D] = []
var _rotors: Array[Node3D] = []
var _train_speed := 10.0
var _air_speed := 0.22
var _boat_speed := 7.0


func _ready() -> void:
	_build_rail_corridor()
	_build_train()
	_build_aircraft()
	_build_helicopter()
	_build_watercraft()


func _process(delta: float) -> void:
	elapsed += delta
	if is_instance_valid(train_root):
		var rail_phase := fposmod(elapsed * _train_speed, 900.0)
		train_root.position = Vector3(-510.0, 1.25, -450.0 + rail_phase)
		train_root.visible = rail_phase < 880.0
	if is_instance_valid(aircraft_root):
		var flight_angle := elapsed * _air_speed
		aircraft_root.position = Vector3(90.0 + cos(flight_angle) * 155.0, 78.0 + sin(flight_angle * 2.0) * 4.0, 40.0 + sin(flight_angle) * 120.0)
		aircraft_root.rotation.y = -flight_angle
	if is_instance_valid(helicopter_root):
		var heli_angle := elapsed * 0.31 + 1.4
		helicopter_root.position = Vector3(110.0 + cos(heli_angle) * 92.0, 48.0 + sin(elapsed * 0.8) * 3.0, 60.0 + sin(heli_angle) * 72.0)
		helicopter_root.rotation.y = -heli_angle
	for rotor in _rotors:
		if is_instance_valid(rotor):
			rotor.rotate_y(delta * 22.0)
	for index in range(boat_roots.size()):
		var boat := boat_roots[index]
		if not is_instance_valid(boat):
			continue
		var phase := elapsed * _boat_speed * (0.72 if index == 1 else 1.0) + float(index) * 2.1
		boat.position = Vector3(610.0 + sin(phase * 0.16) * (8.0 + float(index) * 2.0), 1.15 + sin(phase * 0.8) * 0.07, -650.0 + fposmod(phase * 15.0, 1300.0))
		boat.rotation.y = sin(phase * 0.16) * 0.16


func get_transport_counts() -> Dictionary:
	return {"trains": 1, "aircraft": 1, "helicopters": 1, "watercraft": boat_roots.size(), "total": 3 + boat_roots.size()}


func get_transport_names() -> Array[String]:
	return ["commuter_train", "regional_aircraft", "utility_helicopter", "speedboat", "passenger_ferry", "fishing_boat"]


func _material(color: Color, metallic: float = 0.0, roughness: float = 0.62) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


func _box(parent: Node3D, node_name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	mesh_node.position = position
	mesh_node.material_override = material
	parent.add_child(mesh_node)
	return mesh_node


func _sphere(parent: Node3D, node_name: String, scale: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	mesh_node.mesh = mesh
	mesh_node.scale = scale
	mesh_node.position = position
	mesh_node.material_override = material
	parent.add_child(mesh_node)
	return mesh_node


func _cylinder(parent: Node3D, node_name: String, radius: float, height: float, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_node := MeshInstance3D.new()
	mesh_node.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh_node.mesh = mesh
	mesh_node.position = position
	mesh_node.rotation = rotation
	mesh_node.material_override = material
	parent.add_child(mesh_node)
	return mesh_node


func _build_rail_corridor() -> void:
	var rails := Node3D.new()
	rails.name = "Ambient_Rail_Corridor"
	add_child(rails)
	var ballast := _material(Color(0.23, 0.22, 0.19))
	var sleeper := _material(Color(0.19, 0.15, 0.12))
	var steel := _material(Color(0.34, 0.39, 0.42), 0.82, 0.3)
	var bed := _box(rails, "Rail_Ballast_Bed", Vector3(7.0, 0.24, 910.0), Vector3(-510.0, 0.35, 0.0), ballast)
	for side in [-1.0, 1.0]:
		_box(rails, "Rail_Steel_%s" % side, Vector3(0.16, 0.18, 910.0), Vector3(-510.0 + side * 0.72, 0.58, 0.0), steel)
	for sleeper_index in range(91):
		_box(rails, "Rail_Sleeper_%02d" % sleeper_index, Vector3(3.2, 0.16, 0.42), Vector3(-510.0, 0.49, -450.0 + float(sleeper_index) * 10.0), sleeper)


func _build_train() -> void:
	train_root = Node3D.new()
	train_root.name = "Ambient_Commuter_Train_3D"
	add_child(train_root)
	var body := _material(Color(0.08, 0.28, 0.42), 0.38, 0.34)
	var roof := _material(Color(0.17, 0.20, 0.23), 0.48, 0.32)
	var glass := _material(Color(0.025, 0.12, 0.18), 0.58, 0.2)
	var trim := _material(Color(0.88, 0.66, 0.18), 0.55, 0.28)
	var rubber := _material(Color(0.025, 0.028, 0.032))
	for carriage_index in range(4):
		var carriage := Node3D.new()
		carriage.name = "Train_Carriage_%02d" % carriage_index
		carriage.position.z = -float(carriage_index) * 17.0
		train_root.add_child(carriage)
		_box(carriage, "Carriage_Underframe", Vector3(3.0, 0.55, 15.5), Vector3(0.0, 0.05, 0.0), roof)
		_box(carriage, "Carriage_Main_Shell", Vector3(3.15, 3.05, 15.8), Vector3(0.0, 1.78, 0.0), body)
		_box(carriage, "Carriage_Roof", Vector3(3.25, 0.22, 15.95), Vector3(0.0, 3.42, 0.0), roof)
		_box(carriage, "Carriage_Waist_Accent", Vector3(3.18, 0.16, 15.85), Vector3(0.0, 0.82, 0.0), trim)
		for window_index in range(6):
			var z := -6.0 + float(window_index) * 2.4
			for side in [-1.0, 1.0]:
				_box(carriage, "Passenger_Window", Vector3(0.045, 1.05, 1.55), Vector3(side * 1.59, 2.15, z), glass)
		for wheel_z in [-5.5, 5.5]:
			for side in [-1.0, 1.0]:
				_cylinder(carriage, "Rail_Bogie_Wheel", 0.48, 0.22, Vector3(side * 1.55, -0.18, wheel_z), rubber, Vector3(0.0, 0.0, PI * 0.5))
				_cylinder(carriage, "Bogie_Hub", 0.18, 0.24, Vector3(side * 1.55, -0.18, wheel_z), trim, Vector3(0.0, 0.0, PI * 0.5))
	_box(train_root, "Front_Headlight_Bar", Vector3(2.4, 0.22, 0.08), Vector3(0.0, 1.05, 7.95), trim)


func _build_aircraft() -> void:
	aircraft_root = Node3D.new()
	aircraft_root.name = "Ambient_Regional_Aircraft_3D"
	add_child(aircraft_root)
	var fuselage := _material(Color(0.82, 0.84, 0.83), 0.18, 0.38)
	var wing := _material(Color(0.64, 0.69, 0.72), 0.32, 0.36)
	var glass := _material(Color(0.025, 0.10, 0.16), 0.6, 0.2)
	var accent := _material(Color(0.08, 0.35, 0.52), 0.38, 0.3)
	_box(aircraft_root, "Aircraft_Fuselage", Vector3(2.25, 2.2, 17.0), Vector3.ZERO, fuselage)
	_box(aircraft_root, "Aircraft_Main_Wing", Vector3(28.0, 0.38, 3.5), Vector3(0.0, -0.28, -0.8), wing)
	_box(aircraft_root, "Aircraft_Tail_Wing", Vector3(9.0, 0.26, 1.8), Vector3(0.0, 0.9, -7.0), wing)
	_box(aircraft_root, "Aircraft_Vertical_Fin", Vector3(0.35, 3.2, 2.3), Vector3(0.0, 1.8, -7.0), accent)
	_box(aircraft_root, "Aircraft_Cockpit_Glazing", Vector3(1.7, 0.85, 1.6), Vector3(0.0, 1.15, 7.3), glass)
	for window_index in range(9):
		var z := 4.6 - float(window_index) * 1.12
		for side in [-1.0, 1.0]:
			_sphere(aircraft_root, "Passenger_Cabin_Window", Vector3(0.07, 0.16, 0.23), Vector3(side * 1.13, 0.48, z), glass)
	for side in [-1.0, 1.0]:
		_box(aircraft_root, "Engine_Nacelle", Vector3(1.1, 1.0, 3.3), Vector3(side * 7.0, -0.48, -0.6), accent)


func _build_helicopter() -> void:
	helicopter_root = Node3D.new()
	helicopter_root.name = "Ambient_Utility_Helicopter_3D"
	add_child(helicopter_root)
	var paint := _material(Color(0.13, 0.30, 0.24), 0.34, 0.38)
	var glass := _material(Color(0.02, 0.10, 0.15), 0.55, 0.18)
	var metal := _material(Color(0.28, 0.31, 0.32), 0.78, 0.28)
	_sphere(helicopter_root, "Helicopter_Cabin", Vector3(2.2, 1.55, 3.2), Vector3.ZERO, paint)
	_sphere(helicopter_root, "Helicopter_Cockpit_Glass", Vector3(1.8, 1.0, 1.2), Vector3(0.0, 0.25, 2.1), glass)
	_cylinder(helicopter_root, "Tail_Boom", 0.28, 7.0, Vector3(0.0, 0.35, -4.6), paint, Vector3(PI * 0.5, 0.0, 0.0))
	_box(helicopter_root, "Tail_Fin", Vector3(0.22, 1.6, 1.0), Vector3(0.0, 1.0, -7.7), paint)
	var rotor := Node3D.new()
	rotor.name = "Main_Rotor_Spin_Pivot"
	rotor.position.y = 1.85
	helicopter_root.add_child(rotor)
	_box(rotor, "Rotor_Blade_A", Vector3(15.0, 0.10, 0.32), Vector3.ZERO, metal)
	_box(rotor, "Rotor_Blade_B", Vector3(0.32, 0.10, 15.0), Vector3.ZERO, metal)
	_rotors.append(rotor)
	var tail_rotor := Node3D.new()
	tail_rotor.name = "Tail_Rotor_Spin_Pivot"
	tail_rotor.position = Vector3(0.0, 0.75, -7.7)
	helicopter_root.add_child(tail_rotor)
	_box(tail_rotor, "Tail_Rotor_A", Vector3(1.8, 0.12, 0.16), Vector3.ZERO, metal)
	_box(tail_rotor, "Tail_Rotor_B", Vector3(0.16, 1.8, 0.12), Vector3.ZERO, metal)
	_rotors.append(tail_rotor)
	for side in [-1.0, 1.0]:
		_cylinder(helicopter_root, "Landing_Skid", 0.09, 5.2, Vector3(side * 1.6, -1.35, 0.0), metal, Vector3(0.0, 0.0, PI * 0.5))


func _build_watercraft() -> void:
	var hull_colors: Array[Color] = [Color(0.90, 0.30, 0.10), Color(0.08, 0.32, 0.48), Color(0.20, 0.30, 0.22)]
	var names: Array[String] = ["Speedboat", "Passenger_Ferry", "Fishing_Boat"]
	for index in range(3):
		var boat := Node3D.new()
		boat.name = "Ambient_%s_3D" % names[index]
		add_child(boat)
		boat_roots.append(boat)
		var hull := _material(hull_colors[index], 0.38, 0.32)
		var deck := _material(Color(0.72, 0.73, 0.69), 0.18, 0.48)
		var glass := _material(Color(0.025, 0.12, 0.17), 0.58, 0.2)
		var size := Vector3(3.2, 0.7, 8.0) if index == 1 else Vector3(2.1, 0.62, 5.6)
		_box(boat, "Watercraft_Hull", size, Vector3(0.0, 0.0, 0.0), hull)
		_box(boat, "Deck_Surface", Vector3(size.x * 0.86, 0.16, size.z * 0.82), Vector3(0.0, 0.42, -0.12), deck)
		var cabin_size := Vector3(2.3, 1.15, 2.2) if index == 1 else Vector3(1.25, 0.9, 1.5)
		_box(boat, "Cabin_Structure", cabin_size, Vector3(0.0, 1.0, -0.35), deck)
		_box(boat, "Cabin_Windshield", Vector3(cabin_size.x * 0.82, 0.52, 0.06), Vector3(0.0, 1.12, 0.48), glass)
		if index == 2:
			_cylinder(boat, "Fishing_Mast", 0.055, 3.0, Vector3(0.0, 2.4, -0.8), deck)
			_box(boat, "Fishing_Net_Frame", Vector3(2.8, 0.08, 0.08), Vector3(0.0, 2.8, -1.8), hull)
		if index == 1:
			for deck_side in [-1.0, 1.0]:
				for window_index in range(5):
					_box(boat, "Ferry_Passenger_Window", Vector3(0.06, 0.38, 0.55), Vector3(deck_side * 1.18, 1.45, -1.05 + float(window_index) * 0.48), glass)
