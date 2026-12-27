extends Node3D

const DamageModel = preload("res://Scripts/VehicleDamageModel.gd")
const PedestrianDamageModel = preload("res://Scripts/PedestrianImpactModel.gd")
const EmergencyResponseManager = preload("res://Scripts/EmergencyResponseSystem.gd")
const PolicePursuitManager = preload("res://Scripts/PolicePursuitSystem.gd")
const TrafficLawSystem = preload("res://Scripts/TrafficLawSystem.gd")
const VehicleFuelModel = preload("res://Scripts/VehicleFuelSystem.gd")
const VehicleDynamicsModel = preload("res://Scripts/VehicleDynamicsModel.gd")
const VehiclePanelDeformation = preload("res://Scripts/VehiclePanelDeformation.gd")
const PropertyPortfolioModel = preload("res://Scripts/PropertyPortfolio.gd")
const PassengerTripModel = preload("res://Scripts/PassengerTripSystem.gd")
const CityInstitutionModel = preload("res://Scripts/CityInstitutionSystem.gd")
const BankingModel = preload("res://Scripts/BankingSystem.gd")
const RaceManagerModel = preload("res://Scripts/RaceSystem.gd")
const CollectibleModel = preload("res://Scripts/CollectibleSystem.gd")
const BusinessPortfolioModel = preload("res://Scripts/BusinessPortfolio.gd")
const CityFacilityModel = preload("res://Scripts/CityFacilitySystem.gd")
const PublicTransportModel = preload("res://Scripts/PublicTransportSystem.gd")
const StoryDirector = preload("res://Scripts/StoryDirector.gd")
const WorldVisualFidelity = preload("res://Scripts/WorldVisualFidelity.gd")
const MilitaryBaseSecurityDirector = preload("res://Scripts/MilitaryBaseSecurityDirector.gd")
const WorldSystemsAudit = preload("res://Scripts/WorldSystemsAudit.gd")
const RandomEncounterDirector = preload("res://Scripts/RandomEncounterDirector.gd")
const AmbientTransportFleet = preload("res://Scripts/AmbientTransportFleet.gd")
const WorldAmbientAnimationDirector = preload("res://Scripts/WorldAmbientAnimationDirector.gd")
const CinematicMissionDirector = preload("res://Scripts/CinematicMissionDirector.gd")
const CharacterPerformanceDirector = preload("res://Scripts/CharacterPerformanceDirector.gd")
const NpcTrafficAwareness = preload("res://Scripts/NpcTrafficAwareness.gd")
const WorldAudioDirector = preload("res://Scripts/WorldAudioDirector.gd")
const OpenWorldNavigationDirector = preload("res://Scripts/OpenWorldNavigationDirector.gd")
const RoadGraphTrafficDirector = preload("res://Scripts/RoadGraphTrafficDirector.gd")
const RuntimeDeviceProfiler = preload("res://Scripts/RuntimeDeviceProfiler.gd")

# Expand the existing mainland around the unchanged playable city core.
const MAINLAND_SCALE := 1.8

# Each button independently hit-tests every screen touch in viewport coordinates.
# This avoids relying on Godot's single-control GUI touch capture for simultaneous buttons.
class MultiTouchButton extends Button:
	var active_touch_id := -1

	func _ready() -> void:
		# Handle touch input manually so Godot's native GUI path cannot double-activate this button.
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		focus_mode = Control.FOCUS_NONE
		set_process_input(true)

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree() or not (event is InputEventScreenTouch):
			return
		var local_position: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		var inside := Rect2(Vector2.ZERO, size).has_point(local_position)
		var touch_id: int = event.index

		if event.pressed:
			# One finger can own this button at a time. Other fingers may still use other controls.
			if inside and active_touch_id == -1:
				active_touch_id = touch_id
				set_pressed_no_signal(true)
				emit_signal("button_down")
		elif touch_id == active_touch_id:
			active_touch_id = -1
			set_pressed_no_signal(false)
			emit_signal("button_up")
			# Activate only once, and only if the owning finger is released inside the button.
			if inside:
				emit_signal("pressed")

class VirtualSteeringWheel extends Control:
	signal steering_changed(value: float)
	var steering_value := 0.0
	var dragging := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			dragging = event.pressed
			if dragging:
				_update_steering(event.position.x)
			else:
				accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if dragging:
				_update_steering(event.position.x)
		elif event is InputEventScreenDrag or (event is InputEventMouseMotion and dragging):
			_update_steering(event.position.x)

	func _update_steering(pointer_x: float) -> void:
		steering_value = clampf((pointer_x / maxf(size.x, 1.0) - 0.5) * 2.0, -1.0, 1.0)
		steering_changed.emit(steering_value)
		queue_redraw()

	func _process(delta: float) -> void:
		if not dragging and absf(steering_value) > 0.01:
			steering_value = move_toward(steering_value, 0.0, delta * 2.8)
			steering_changed.emit(steering_value)
			queue_redraw()

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.43
		draw_circle(center, radius, Color(0.035, 0.045, 0.06, 0.78))
		draw_arc(center, radius, 0.0, TAU, 64, Color(0.82, 0.86, 0.92), 7.0, true)
		draw_set_transform(center, steering_value * 0.85, Vector2.ONE)
		draw_line(Vector2(0, -radius * 0.88), Vector2.ZERO, Color(0.9, 0.92, 0.96), 8.0, true)
		draw_line(Vector2(-radius * 0.78, radius * 0.35), Vector2.ZERO, Color(0.9, 0.92, 0.96), 8.0, true)
		draw_line(Vector2(radius * 0.78, radius * 0.35), Vector2.ZERO, Color(0.9, 0.92, 0.96), 8.0, true)
		draw_circle(Vector2.ZERO, radius * 0.16, Color(0.16, 0.2, 0.26))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

class VirtualMoveJoystick extends Control:
	signal direction_changed(value: Vector2)
	var direction := Vector2.ZERO
	var active := false
	var touch_id := -1
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and not active:
				active = true
				touch_id = event.index
				_update_direction(event.position)
			elif not event.pressed and event.index == touch_id:
				active = false
				touch_id = -1
				direction = Vector2.ZERO
				direction_changed.emit(direction)
				queue_redraw()
		elif event is InputEventScreenDrag and active and event.index == touch_id:
			_update_direction(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			active = event.pressed
			if active:
				_update_direction(event.position)
			else:
				direction = Vector2.ZERO
				direction_changed.emit(direction)
				queue_redraw()
		elif event is InputEventMouseMotion and active:
			_update_direction(event.position)
	func _update_direction(pointer: Vector2) -> void:
		var offset := pointer - size * 0.5
		var limit := minf(size.x, size.y) * 0.38
		direction = (offset / maxf(limit, 1.0)).limit_length(1.0)
		if direction.length() < 0.12:
			direction = Vector2.ZERO
		direction_changed.emit(direction)
		queue_redraw()
	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.42
		draw_circle(center, radius, Color(0.025, 0.045, 0.065, 0.58))
		draw_arc(center, radius, 0.0, TAU, 64, Color(0.82, 0.9, 0.96, 0.8), 3.0, true)
		draw_circle(center + direction * radius * 0.58, radius * 0.34, Color(0.22, 0.72, 0.9, 0.82))

var world_systems_audit: Dictionary = {}
var open_world_navigation: Node
var transport_fleet_director: Node3D
var transport_piloting := false
var transport_pilot_kind := ""
var transport_pilot_node: Node3D
var city_material_cache: Dictionary = {}
var city_road_material: ShaderMaterial
var city_road_shape_cache: Dictionary = {}
var city_box_mesh_cache: Dictionary = {}
var city_tank_mesh: CylinderMesh
var city_tank_lid_mesh: CylinderMesh
var city_tank_pipe_mesh: CylinderMesh
var city_streetlight_pole_mesh: CylinderMesh
var city_tree_trunk_mesh: CylinderMesh
var city_tree_canopy_mesh: SphereMesh
var city_window_materials: Array[StandardMaterial3D] = []
var city_window_material: StandardMaterial3D
var traffic_wheel_pivots: Array[Node3D] = []
var traffic_brake_lamps: Array[Array] = []
var traffic_light_phase := 0
var traffic_light_timer := 0.0
var traffic_positive_red_lamps: Array[MeshInstance3D] = []
var traffic_positive_yellow_lamps: Array[MeshInstance3D] = []
var traffic_positive_green_lamps: Array[MeshInstance3D] = []
var traffic_negative_red_lamps: Array[MeshInstance3D] = []
var traffic_negative_yellow_lamps: Array[MeshInstance3D] = []
var traffic_negative_green_lamps: Array[MeshInstance3D] = []
var pedestrian_wait_lamps: Array[MeshInstance3D] = []
var pedestrian_walk_lamps: Array[MeshInstance3D] = []
var city_sun: DirectionalLight3D
var city_environment: Environment
var weather_controller: Node3D
var weather_button: Button
var rain_enabled := false
var weather_mode := "clear"
var city_sky_material: ProceduralSkyMaterial
var time_of_day := 0.36
var day_night_visual_refresh := 0.0
var city_light_culling_refresh := 0.0
var graphics_quality := 2 # Desktop-first default: highest authored quality preset
var graphics_quality_button: Button
var day_night_button: Button
var city_street_lights: Array[OmniLight3D] = []
var home_interior_lights: Array[OmniLight3D] = []
var night_lighting_state := -1
var world_clock_label: Label
var world_clock_refresh := 0.0
var world_time_save_refresh := 0.0
var interaction_proximity_refresh := 0.0

var player: CharacterBody3D
var car: CharacterBody3D
var wildlife_director: Node3D
var world_population_director: Node3D
var random_encounter_director: Node3D
var nearest_random_encounter := false
var enter_exit_button: Button
var vehicle_door_pivot: Node3D
var vehicle_action_busy := false
var vehicle_interaction_range := 5.8
var vehicle_door_open := false
var vehicle_door_damage_area: Area3D
var vehicle_door_jammed := false
var vehicle_door_detached := false
var car_paint: MeshInstance3D
var paint_index := 0
var suv_visual: Node3D
var suv_model: Node3D
var sport_model: Node3D
var suv_paint: MeshInstance3D
var selected_suv := false
var bike_selected := false
var bike_visual: Node3D
var bike_wheel_pivots: Array[Node3D] = []
var bike_lean_angle := 0.0
var sport_spoiler: Node3D
var spoiler_enabled := true
var engine_upgrade_level := 0
var engine_upgrade_button: Button
var fuel_efficiency_level := 0
var fuel_efficiency_button: Button
var nitro_pressed := false
var nitro_energy := 3.0
var drift_pressed := false
var handbrake_pressed := false
var turn_signal_mode := 0 # 0 = automatic, 1 = left, 2 = right, 3 = hazards
var handbrake_button: Button
var sport_rims: Array[MeshInstance3D] = []
var suv_rims: Array[MeshInstance3D] = []
var rim_index := 0
var rim_colors: Array[Color] = [Color(0.78, 0.82, 0.88), Color(0.12, 0.14, 0.18), Color(0.82, 0.48, 0.16), Color(0.25, 0.72, 0.68)]
var rim_names: Array[String] = ["SILVER", "GRAPHITE", "BRONZE", "TEAL"]
var current_paint_color := Color(0.88, 0.12, 0.08)
var finish_index := 1
var finish_names: Array[String] = ["MATTE", "GLOSS", "METALLIC"]
var paint_colors: Array[Color] = [Color(0.88, 0.12, 0.08), Color(0.08, 0.32, 0.92), Color(0.95, 0.68, 0.08), Color(0.08, 0.62, 0.34)]
var paint_names: Array[String] = ["RED", "BLUE", "GOLD", "GREEN"]
var camera: Camera3D
var camera_yaw := 0.0
var camera_pitch := 0.48
var first_person_pitch := 0.0
var first_person_mode := false
var camera_mode_button: Button
var camera_dragging := false
var camera_touch_index := -1
var camera_touch_positions: Dictionary = {}
var camera_pinch_distance := 0.0
var last_vehicle_toggle_msec := -1000
var camera_drag_sensitivity := 0.0011
var camera_zoom := 1.0
var driving := false
var move_dir := Vector2.ZERO
var steer_input := 0.0
var left_steer_held := false
var right_steer_held := false
var throttle_input := 0.0
var brake_pressed := false
var speed := 0.0
var status_label: Label
var mission_label: Label
var checkpoint: Node3D
var checkpoint_tag: Label3D
var mission_index := 0
var mission_complete := false
var mission_points: Array[Vector3] = [
	Vector3(0, 0.18, -39),
	Vector3(0, 0.18, 39),
	Vector3(-39, 0.18, 0)
]
var mission_names: Array[String] = ["FIRST DRIVE", "NORTH GATE", "WEST AVENUE"]
var traffic_cars: Array[Node3D] = []
var pedestrians: Array[Dictionary] = []
var npc_talk_button: Button
var nearest_pedestrian_index := -1
var pedestrian_dialogue_counts: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
var pedestrian_met: Array[bool] = [false, false, false, false, false, false, false, false]
var pedestrian_relationships: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]
var npc_ai_refresh := 0.0
var city_reputation := 0
var interactive_shop_created := false
var shop_door_pivot: Node3D
var shop_entrance_position := Vector3.ZERO
var shop_counter_position := Vector3.ZERO
var shop_door_open := false
var shop_interaction_button: Button
var shop_purchase_button: Button
var cash_balance := 250
var water_bottles := 0
var snack_bars := 0
var fuel_level := 100.0
var vehicle_fuel_model = VehicleFuelModel.new()
var vehicle_dynamics_model = VehicleDynamicsModel.new()
var fuel_grade_index := 0
var fuel_grade_button: Button
var refuel_button: Button
var property_portfolio = PropertyPortfolioModel.new()
var property_action_button: Button
var property_upgrade_button: Button
var nearest_property_index := -1
var property_nodes: Array[Node3D] = []
var property_interior_nodes: Array[Node3D] = []
var active_property_interior_index := -1
var active_property_floor := 1
var property_return_position := Vector3.ZERO
var property_exit_button: Button
var property_floor_up_button: Button
var property_floor_down_button: Button
var property_visual_upgrade_levels: Array[int] = [-1, -1, -1]
var city_institution_service = CityInstitutionModel.new()
var institution_action_button: Button
var institution_nodes: Array[Node3D] = []
var nearest_institution_index := -1
var banking_system = BankingModel.new()
var bank_balance := 0
var bank_node: Node3D
var bank_deposit_button: Button
var bank_withdraw_button: Button
var race_system = RaceManagerModel.new()
var race_start_button: Button
var race_hud_label: Label
var race_start_positions: Array[Vector3] = []
var race_markers_by_race: Array = []
var nearest_race_index := -1
var collectible_system = CollectibleModel.new()
var collectible_nodes: Array[Node3D] = []
var collectible_action_button: Button
var nearest_collectible_index := -1
var business_portfolio = BusinessPortfolioModel.new()
var business_nodes: Array[Node3D] = []
var business_action_button: Button
var business_upgrade_button: Button
var nearest_business_index := -1
var city_facility_service = CityFacilityModel.new()
var facility_nodes: Array[Node3D] = []
var facility_action_button: Button
var nearest_facility_index := -1
var driving_skill_level := 0
var public_transport_system = PublicTransportModel.new()
var city_bus_nodes: Array[Node3D] = []
var vehicle_condition := 100.0
var vehicle_damage_model = DamageModel.new()
var vehicle_total_wreck := false
var vehicle_damage_visual_root: Node3D
var vehicle_damage_marks: Dictionary = {}
var vehicle_damage_dent_nodes: Dictionary = {}
var vehicle_damage_part_nodes: Dictionary = {}
var wreck_effect_root: Node3D
var wreck_fire_particles: GPUParticles3D
var wreck_blast_particles: GPUParticles3D
var collision_spark_particles: GPUParticles3D
var collision_debris_particles: GPUParticles3D
var wreck_fire_light: OmniLight3D
var wreck_presentation_started := false
var pedestrian_damage_model = PedestrianDamageModel.new()
var emergency_response_events: Array[Dictionary] = []
var emergency_response_system: Node3D
var police_pursuit_system: Node3D
var traffic_law_system = TrafficLawSystem.new()
var speed_camera_positions: Array[Vector3] = [Vector3(4.8, 0.0, -60.0), Vector3(-4.8, 0.0, 60.0)]
var speed_camera_flash_lights: Array[OmniLight3D] = []
var speed_camera_flash_timer := 0.0
var active_speed_camera_flash := -1
var pedestrian_wasted_feedback_timer := 0.0
var service_station_positions: Array[Vector3] = []
var service_button: Button
var vehicle_status_label: Label
var wallet_label: Label
var stamina_label: Label
var shop_drink_button: Button
var shop_snack_button: Button
var snack_eat_button: Button
var stamina := 100.0
var brake_lamps: Array[MeshInstance3D] = []
var reverse_lamps: Array[MeshInstance3D] = []
var headlight_nodes: Array[SpotLight3D] = []
var headlamp_meshes: Array[MeshInstance3D] = []
var headlights_enabled := true
var camera_base_fov := 70.0
var drift_intensity := 0.0
var collision_feedback_timer := 0.0
var steering_visual := 0.0
var turn_signal_lamps: Array[MeshInstance3D] = []
var signal_blink_timer := 0.0
var steering_mode := 0 # 0 = buttons, 1 = virtual wheel
var steering_wheel: VirtualSteeringWheel
var steering_buttons: Array[Button] = []
var steering_mode_button: Button
var sport_wheel_pivots: Array[Node3D] = []
var suv_wheel_pivots: Array[Node3D] = []
var wheel_roll := 0.0
var engine_audio: AudioStreamPlayer3D
var exhaust_audio: AudioStreamPlayer3D
var gear_shift_audio: AudioStreamPlayer3D
var recorded_exhaust_audio: AudioStreamPlayer3D
var recorded_exhaust_cooldown := 0.0
var engine_gear := 1
var engine_shift_cooldown := 0.0
var engine_rpm := 900.0
var gear_selector_visual: Node3D
var horn_audio: AudioStreamPlayer3D
var horn_pressed := false
var move_joystick: VirtualMoveJoystick
var on_foot_buttons: Array[Control] = []
var vehicle_buttons: Array[Control] = []
var run_pressed := false
var jump_requested := false
var character_index := 0
var character_names: Array[String] = ["MARCUS", "FELIX", "DAMIAN"]
var character_visuals: Array[Node3D] = []
var protagonist_life_director: Node
var character_idle_clock := 0.0
# Animation selection is state-driven; refresh at 8 Hz instead of traversing rig nodes every rendered frame.
var character_animation_refresh := 0.0
var character_button: Button
var wardrobe_button: Button
var character_outfit_index: Array[int] = [0, 0, 0]
var pause_menu_panel: PanelContainer
var pause_menu_backdrop: ColorRect
var mission_select_panel: PanelContainer
var mission_select_return_to_pause := false
var mission_chapter_buttons: Array[Button] = []
var mission_progress_labels: Array[Label] = []
var mission_portrait_viewports: Array[SubViewport] = []
var cheat_codes_button: Button
var cheat_code_input: LineEdit
var cheat_codes_enabled := false
var character_home_positions: Array[Vector3] = [Vector3(-112, 0, -112), Vector3(112, 0, -112), Vector3(-112, 0, 112)]
var character_home_names: Array[String] = ["MARCUS' FAMILY HOME", "FELIX' CITY APARTMENT", "DAMIAN'S RIVERSIDE HOUSE"]
var character_home_nodes: Array[Node3D] = []
var character_world_positions: Array[Vector3] = [Vector3(-5, 1, 5), Vector3(112, 1.2, -119.5), Vector3(-112, 1.2, 104.5)]
var character_cash: Array[int] = [250, 180, 320]
var personal_mission_marker: MeshInstance3D
var side_job_marker: MeshInstance3D
var side_job_passenger: Node3D
var passenger_trip = PassengerTripModel.new()
var side_job_active := false
var side_job_index := 0
var side_job_stage := 0
var side_job_completed := 0
var side_job_time_remaining := 0.0
var side_job_time_limit := 180.0
var side_job_names: Array[String] = ["COURIER RUN", "FOOD DELIVERY", "PASSENGER PICKUP", "EXPRESS PARCEL"]
var side_job_pickups: Array[Vector3] = [Vector3(-15, 0, 15), Vector3(0, 0, 0), Vector3(-96, 0, 0), Vector3(96, 0, 0)]
var side_job_dropoffs: Array[Vector3] = [Vector3(0, 0, -96), Vector3(96, 0, 96), Vector3(0, 0, 96), Vector3(-96, 0, -96)]
var side_job_rewards: Array[int] = [180, 220, 200, 260]
var character_autosave_timer := 0.0
var character_mission_steps: Array[int] = [0, 0, 0]
var character_mission_active: Array[bool] = [false, false, false]
var character_mission_completed: Array[int] = [0, 0, 0]
var character_mission_route_stage: Array[int] = [0, 0, 0]
var character_mission_time_remaining: Array[float] = [0.0, 0.0, 0.0]
var life_menu_panel: PanelContainer
var life_character_label: Label
var life_profile_label: Label
var life_mission_label: Label
var side_job_label: Label
var side_job_button: Button
var mission_catalog_label: Label
var story_dialogue_panel: PanelContainer
var story_dialogue_title: Label
var story_dialogue_text: Label
var story_dialogue_continue: Button
var story_letterbox_top: ColorRect
var story_letterbox_bottom: ColorRect
var story_interaction_pending := false
var story_camera_fov_offset := 0.0
var story_camera_tween: Tween
var world_stats_label: Label
var life_track_button: Button
var home_rest_button: Button
var phone_menu_panel: PanelContainer
var phone_number_input: LineEdit
var main_menu_panel: PanelContainer
var main_menu_backdrop: ColorRect
var settings_panel: PanelContainer
var credits_panel: PanelContainer
var garage_scroll: ScrollContainer
var master_volume_linear := 1.0
var settings_return_to_pause := false
var credits_return_to_main := true
var settings_graphics_button: Button
var settings_steering_button: Button
var settings_camera_button: Button
var master_volume_label: Label

func _ready() -> void:
	_load_saved_settings()
	_build_city()
	_build_character_homes()
	_build_player()
	_build_car()
	_build_wildlife_director()
	_build_motorcycle_visual()
	_apply_selected_vehicle_visual()
	_build_traffic()
	_build_pedestrians()
	_build_world_population_director()
	_build_random_encounter_director()
	_build_protagonist_life_director()
	_build_emergency_response_system()
	police_pursuit_system = PolicePursuitManager.new()
	police_pursuit_system.name = "Police_Pursuit_System"
	add_child(police_pursuit_system)
	police_pursuit_system.connect("player_arrested", _on_player_arrested)
	_build_camera()
	_build_ui()
	open_world_navigation = OpenWorldNavigationDirector.new()
	open_world_navigation.name = "Open_World_Navigation_Director"
	add_child(open_world_navigation)
	open_world_navigation.call("setup", self, player, car)
	_build_vehicle_audio()
	_apply_master_volume()
	_apply_graphics_upgrade()
	_build_weather_system()
	transport_fleet_director = AmbientTransportFleet.new()
	transport_fleet_director.name = "Ambient_Transport_Fleet"
	add_child(transport_fleet_director)
	var world_animation_director := WorldAmbientAnimationDirector.new()
	world_animation_director.name = "World_Ambient_Animation_Director"
	add_child(world_animation_director)
	var cinematic_mission_director := CinematicMissionDirector.new()
	cinematic_mission_director.name = "Cinematic_Mission_Director"
	add_child(cinematic_mission_director)
	cinematic_mission_director.dialogue_requested.connect(_on_cinematic_dialogue_requested)
	cinematic_mission_director.camera_intent_requested.connect(_on_cinematic_camera_intent)
	var character_performance_director := CharacterPerformanceDirector.new()
	character_performance_director.name = "Character_Performance_Director"
	add_child(character_performance_director)
	var npc_traffic_awareness := NpcTrafficAwareness.new()
	npc_traffic_awareness.name = "NPC_Traffic_Awareness"
	add_child(npc_traffic_awareness)
	var world_audio_director := WorldAudioDirector.new()
	world_audio_director.name = "World_Audio_Director"
	add_child(world_audio_director)
	var road_graph_traffic_director := RoadGraphTrafficDirector.new()
	road_graph_traffic_director.name = "Road_Graph_Traffic_Director"
	add_child(road_graph_traffic_director)
	var runtime_device_profiler := RuntimeDeviceProfiler.new()
	runtime_device_profiler.name = "Runtime_Device_Profiler"
	add_child(runtime_device_profiler)
	steering_mode_button.text = "STEER: WHEEL" if steering_mode == 1 else "STEER: BUTTONS"
	steering_wheel.visible = steering_mode == 1
	for button in steering_buttons:
		button.visible = steering_mode == 0
	for light in headlight_nodes:
		light.visible = headlights_enabled
	for lamp in headlamp_meshes:
		var lamp_material := lamp.material_override as StandardMaterial3D
		if lamp_material:
			lamp_material.emission_energy_multiplier = 0.7 if headlights_enabled else 0.0
	_update_control_visibility()
	call_deferred("_refresh_world_systems_audit")


func _build_world_population_director() -> void:
	var population_script := load("res://Scripts/WorldPopulationDirector.gd") as Script
	if population_script == null:
		push_warning("World population director is unavailable; base city population remains active.")
		return
	world_population_director = Node3D.new()
	world_population_director.set_script(population_script)
	world_population_director.name = "World_Population_Director"
	add_child(world_population_director)
	world_population_director.call("configure", car if is_instance_valid(car) else player, graphics_quality)


func _build_random_encounter_director() -> void:
	random_encounter_director = RandomEncounterDirector.new()
	random_encounter_director.name = "Random_World_Encounter_Director"
	add_child(random_encounter_director)
	random_encounter_director.call("configure", player)


func _build_wildlife_director() -> void:
	var wildlife_script := load("res://Scripts/WildlifeDirector.gd") as Script
	if wildlife_script == null:
		push_warning("WildlifeDirector.gd could not be loaded")
		return
	wildlife_director = Node3D.new()
	wildlife_director.name = "Ambient_Wildlife_Director"
	wildlife_director.set_script(wildlife_script)
	add_child(wildlife_director)
	wildlife_director.call("configure", car if is_instance_valid(car) else player, graphics_quality)


func _refresh_world_systems_audit() -> void:
	world_systems_audit = WorldSystemsAudit.inspect_world(self)
	if OS.is_debug_build():
		print("WORLD_SYSTEMS_AUDIT ", world_systems_audit)


func _on_player_arrested(fine: int) -> void:
	race_system.cancel()
	for race_markers in race_markers_by_race:
		for race_marker in race_markers:
			(race_marker as MeshInstance3D).visible = false
	cash_balance = maxi(0, cash_balance - fine)
	speed = 0.0
	if is_instance_valid(car):
		car.velocity = Vector3.ZERO
	if is_instance_valid(player):
		player.velocity = Vector3.ZERO
	var release_position: Vector3 = character_home_positions[character_index]
	if is_instance_valid(player):
		player.global_position = release_position
	if is_instance_valid(car):
		car.global_position = release_position + Vector3(4.0, 0.0, 0.0)
	driving = false
	_update_control_visibility()
	_refresh_wallet()
	status_label.text = "BUSTED  •  $%d fine paid  •  Released at home" % fine
	_save_game_settings()


func _build_weather_system() -> void:
	var weather_script := load("res://Scripts/WeatherController.gd") as Script
	if weather_script == null:
		push_warning("Weather controller script could not be loaded.")
		return
	weather_controller = weather_script.new()
	weather_controller.name = "Weather_Controller"
	add_child(weather_controller)
	weather_controller.call("configure", city_environment, camera, city_sun, graphics_quality)
	weather_controller.call("set_weather", weather_mode)
	_apply_road_weather_visuals()
	_refresh_weather_button()


func _apply_road_weather_visuals() -> void:
	# The shared asphalt shader shifts from dry grain to wet reflective patches with rain.
	if city_road_material != null:
		city_road_material.set_shader_parameter("wetness", 0.74 if rain_enabled else 0.16)
	# The complete mainland heightfield shares the same weather state as the roads.
	var terrain_instance := find_child("Mainland_Hills_And_Valleys", true, false) as MeshInstance3D
	if is_instance_valid(terrain_instance) and terrain_instance.material_override is ShaderMaterial:
		var terrain_material := terrain_instance.material_override as ShaderMaterial
		terrain_material.set_shader_parameter("wetness", 0.62 if rain_enabled else 0.08)
	# Rain also roughens and disturbs both the open sea and the shared river/pool surface.
	var rain_level := 1.0 if rain_enabled else 0.0
	var sea_surface := find_child("Open_Water_Sea_Surface", true, false) as MeshInstance3D
	if is_instance_valid(sea_surface) and sea_surface.material_override is ShaderMaterial:
		(sea_surface.material_override as ShaderMaterial).set_shader_parameter("rain_intensity", rain_level)
	var river_surface := find_child("Mainland_Meandering_River", true, false) as MeshInstance3D
	if is_instance_valid(river_surface) and river_surface.material_override is ShaderMaterial:
		(river_surface.material_override as ShaderMaterial).set_shader_parameter("rain_intensity", rain_level)
	# Rain darkens foliage and facade concrete subtly, while preserving their authored albedo.
	for candidate in find_children("*", "MultiMeshInstance3D", true, false):
		var foliage_batch := candidate as MultiMeshInstance3D
		if is_instance_valid(foliage_batch):
			_set_world_weather_shader_parameter(foliage_batch.material_override, "foliage_canopy.gdshader", "rain_wetness", rain_level)
			_set_world_weather_shader_parameter(foliage_batch.material_override, "foliage_canopy.gdshader", "wind_strength", 0.052 if rain_enabled else 0.028)
	for candidate in find_children("*", "MeshInstance3D", true, false):
		var world_mesh := candidate as MeshInstance3D
		if not is_instance_valid(world_mesh):
			continue
		_set_world_weather_shader_parameter(world_mesh.material_override, "architecture_facade.gdshader", "rain_wetness", rain_level)
		if world_mesh.mesh != null:
			for surface_index in range(world_mesh.mesh.get_surface_count()):
				var surface_material := world_mesh.get_surface_override_material(surface_index)
				if surface_material == null:
					surface_material = world_mesh.mesh.surface_get_material(surface_index)
				_set_world_weather_shader_parameter(surface_material, "architecture_facade.gdshader", "rain_wetness", rain_level)
				_set_building_material_wetness(surface_material, rain_level)
		_set_building_material_wetness(world_mesh.material_override, rain_level)


func _prepare_building_weather_materials(building_root: Node3D) -> void:
	if building_root == null:
		return
	for candidate in building_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		if mesh_instance.material_override is StandardMaterial3D:
			mesh_instance.material_override = (mesh_instance.material_override as StandardMaterial3D).duplicate()
			_set_building_material_wetness(mesh_instance.material_override, 1.0 if rain_enabled else 0.0)
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var surface_material := mesh_instance.get_surface_override_material(surface_index)
			if surface_material == null:
				surface_material = mesh_instance.mesh.surface_get_material(surface_index)
			if surface_material is StandardMaterial3D:
				var unique_material := (surface_material as StandardMaterial3D).duplicate()
				mesh_instance.set_surface_override_material(surface_index, unique_material)
				_set_building_material_wetness(unique_material, 1.0 if rain_enabled else 0.0)


func _set_building_material_wetness(material: Material, wetness: float) -> void:
	if not material is StandardMaterial3D:
		return
	var standard_material := material as StandardMaterial3D
	if not standard_material.has_meta("dv_dry_albedo"):
		standard_material.set_meta("dv_dry_albedo", standard_material.albedo_color)
		standard_material.set_meta("dv_dry_roughness", standard_material.roughness)
	var dry_albedo: Color = standard_material.get_meta("dv_dry_albedo")
	var dry_roughness: float = float(standard_material.get_meta("dv_dry_roughness"))
	var wet := clampf(wetness, 0.0, 1.0)
	standard_material.albedo_color = dry_albedo.lerp(dry_albedo * Color(0.70, 0.77, 0.80), wet * 0.20)
	standard_material.roughness = lerpf(dry_roughness, minf(dry_roughness, 0.48), wet * 0.72)
	standard_material.set_meta("dv_rain_wetness", wet)


func _set_world_weather_shader_parameter(material: Material, shader_filename: String, parameter: StringName, value: Variant) -> void:
	if not material is ShaderMaterial:
		return
	var shader_material := material as ShaderMaterial
	if shader_material.shader == null or not shader_material.shader.resource_path.ends_with(shader_filename):
		return
	shader_material.set_shader_parameter(parameter, value)


func _toggle_weather() -> void:
	var modes: Array[String] = ["clear", "rain", "storm", "fog"]
	weather_mode = modes[(modes.find(weather_mode) + 1) % modes.size()]
	rain_enabled = weather_mode == "rain" or weather_mode == "storm"
	if is_instance_valid(weather_controller):
		weather_controller.call("set_weather", weather_mode)
	_apply_road_weather_visuals()
	_refresh_weather_button()
	status_label.text = "WEATHER  •  " + weather_mode.to_upper() + " conditions"
	_save_game_settings()


func _refresh_weather_button() -> void:
	if is_instance_valid(weather_button):
		weather_button.text = "WEATHER: " + weather_mode.to_upper()


func _apply_graphics_upgrade() -> void:
	# Mobile-friendly sky, restrained distance haze and filmic color grading.
	if city_environment != null:
		var sky := Sky.new()
		city_sky_material = ProceduralSkyMaterial.new()
		var sky_material := city_sky_material
		sky_material.sky_top_color = Color(0.12, 0.29, 0.48)
		sky_material.sky_horizon_color = Color(0.68, 0.76, 0.82)
		sky_material.ground_bottom_color = Color(0.10, 0.12, 0.13)
		sky_material.ground_horizon_color = Color(0.48, 0.50, 0.48)
		sky_material.use_debanding = true
		sky.sky_material = sky_material
		city_environment.sky = sky
		city_environment.background_mode = Environment.BG_SKY
		city_environment.fog_enabled = true
		city_environment.fog_light_color = Color(0.62, 0.69, 0.74)
		city_environment.fog_density = [0.0008, 0.0011, 0.00135][graphics_quality]
		city_environment.fog_sky_affect = 0.22
		city_environment.glow_enabled = graphics_quality >= 1
		city_environment.glow_intensity = [0.0, 0.24, 0.34][graphics_quality]
		city_environment.glow_strength = 0.42
		city_environment.glow_bloom = 0.025
		city_environment.adjustment_enabled = true
		city_environment.adjustment_contrast = [1.025, 1.045, 1.075][graphics_quality]
		city_environment.adjustment_saturation = [1.035, 1.07, 1.12][graphics_quality]
	if is_instance_valid(city_sun):
		city_sun.shadow_enabled = graphics_quality >= 1
		city_sun.shadow_bias = 0.055
		city_sun.directional_shadow_max_distance = [48.0, 78.0, 110.0][graphics_quality]
		city_sun.light_angular_distance = 0.35
	# Cull small facade/crosswalk MultiMesh details at distance on low-memory phones.
	var detail_visibility_end: float = [110.0, 175.0, 245.0][graphics_quality]
	for detail_node in find_children("*", "MultiMeshInstance3D", true, false):
		var detail_instance := detail_node as MultiMeshInstance3D
		detail_instance.visibility_range_end = detail_visibility_end
	# Give every selected body paint a more convincing automotive finish at higher presets.
	for paint_mesh in [car_paint, suv_paint]:
		if is_instance_valid(paint_mesh):
			var paint_material := paint_mesh.material_override as StandardMaterial3D
			if paint_material:
				paint_material.metallic = [0.22, 0.42, 0.58][graphics_quality]
				paint_material.roughness = [0.48, 0.34, 0.24][graphics_quality]
				paint_material.clearcoat_enabled = true
				paint_material.clearcoat = [0.08, 0.22, 0.38][graphics_quality]
				paint_material.clearcoat_roughness = [0.42, 0.28, 0.18][graphics_quality]
	# Improve material response on the two player vehicles without changing their saved paint.
	for vehicle_root in [car, suv_visual]:
		if not is_instance_valid(vehicle_root):
			continue
		for mesh_node in vehicle_root.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := mesh_node as MeshInstance3D
			var material := mesh_instance.material_override as StandardMaterial3D
			if material == null:
				continue
			if material.albedo_color.r > 0.25 and material.albedo_color.b < 0.35:
				material.metallic = maxf(material.metallic, 0.32)
				material.roughness = minf(material.roughness, 0.34)
	var visual_report: Dictionary = WorldVisualFidelity.apply_world(self, city_environment, city_sun, graphics_quality)
	if OS.is_debug_build():
		print("WORLD_VISUAL_FIDELITY ", visual_report)
	if is_instance_valid(weather_controller) and is_instance_valid(city_environment):
		weather_controller.call("refresh_base_fog_density", city_environment.fog_density)
	_update_day_night_visuals()
	_update_graphics_quality_button()


func _load_saved_settings() -> void:
	var config := ConfigFile.new()
	if config.load("user://dhaka_velocity.cfg") != OK:
		return
	graphics_quality = 2 # Ignore old mobile/performance preference for the desktop-first release target.
	paint_index = clampi(int(config.get_value("garage", "paint_index", paint_index)), 0, paint_colors.size() - 1)
	current_paint_color = config.get_value("garage", "paint_color", paint_colors[paint_index])
	finish_index = clampi(int(config.get_value("garage", "finish_index", finish_index)), 0, finish_names.size() - 1)
	rim_index = clampi(int(config.get_value("garage", "rim_index", rim_index)), 0, rim_colors.size() - 1)
	selected_suv = bool(config.get_value("garage", "selected_suv", selected_suv))
	bike_selected = bool(config.get_value("garage", "bike_selected", bike_selected))
	spoiler_enabled = bool(config.get_value("garage", "spoiler_enabled", spoiler_enabled))
	engine_upgrade_level = clampi(int(config.get_value("garage", "engine_upgrade_level", engine_upgrade_level)), 0, 3)
	fuel_efficiency_level = clampi(int(config.get_value("garage", "fuel_efficiency_level", fuel_efficiency_level)), 0, 3)
	headlights_enabled = bool(config.get_value("garage", "headlights_enabled", headlights_enabled))
	steering_mode = clampi(int(config.get_value("controls", "steering_mode", steering_mode)), 0, 1)
	master_volume_linear = clampf(float(config.get_value("audio", "master_volume", master_volume_linear)), 0.0, 1.0)
	first_person_mode = bool(config.get_value("camera", "first_person", first_person_mode))
	character_index = clampi(int(config.get_value("characters", "selected", character_index)), 0, 2)
	cash_balance = maxi(0, int(config.get_value("economy", "cash", cash_balance)))
	if config.has_section_key("characters", "cash_balances"):
		var saved_cash: Array = config.get_value("characters", "cash_balances", [])
		for i in range(mini(3, saved_cash.size())):
			character_cash[i] = maxi(0, int(saved_cash[i]))
		cash_balance = character_cash[character_index]
	else:
		character_cash[character_index] = cash_balance
	property_portfolio.load_save_data(config.get_value("property_portfolio", "state", {}))
	bank_balance = maxi(0, int(config.get_value("banking", "balance", bank_balance)))
	driving_skill_level = clampi(int(config.get_value("player", "driving_skill_level", driving_skill_level)),0,3)
	race_system.load_save_data(config.get_value("races", "state", {}))
	collectible_system.load_save_data(config.get_value("collectibles", "state", {}))
	business_portfolio.load_save_data(config.get_value("businesses", "state", {}))
	water_bottles = maxi(0, int(config.get_value("economy", "water_bottles", water_bottles)))
	snack_bars = maxi(0, int(config.get_value("economy", "snack_bars", snack_bars)))
	fuel_level = clampf(float(config.get_value("vehicle", "fuel", fuel_level)), 0.0, 100.0)
	fuel_grade_index = clampi(int(config.get_value("vehicle", "fuel_grade", fuel_grade_index)), 0, 2)
	vehicle_condition = clampf(float(config.get_value("vehicle", "condition", vehicle_condition)), 0.0, 100.0)
	vehicle_damage_model.load_save_data(config.get_value("vehicle", "damage_state", {}))
	vehicle_total_wreck = vehicle_damage_model.total_wreck
	cheat_codes_enabled = bool(config.get_value("gameplay", "cheat_codes_enabled", cheat_codes_enabled))
	time_of_day = clampf(float(config.get_value("world", "time_of_day", time_of_day)), 0.0, 1.0)
	rain_enabled = bool(config.get_value("world", "rain_enabled", rain_enabled))
	weather_mode = String(config.get_value("world", "weather_mode", "rain" if rain_enabled else "clear"))
	if not ["clear", "rain", "storm", "fog"].has(weather_mode):
		weather_mode = "rain" if rain_enabled else "clear"
	rain_enabled = weather_mode == "rain" or weather_mode == "storm"
	var saved_talk_counts: Array = config.get_value("city", "pedestrian_dialogue_counts", [])
	for i in range(mini(6, saved_talk_counts.size())):
		pedestrian_dialogue_counts[i] = maxi(0, int(saved_talk_counts[i]))
	var saved_met: Array = config.get_value("city", "pedestrian_met", [])
	for i in range(mini(6, saved_met.size())):
		pedestrian_met[i] = bool(saved_met[i])
	var saved_relationships: Array = config.get_value("city", "pedestrian_relationships", [])
	for i in range(mini(6, saved_relationships.size())):
		pedestrian_relationships[i] = clampi(int(saved_relationships[i]), 0, 100)
	city_reputation = maxi(0, int(config.get_value("city", "reputation", city_reputation)))
	traffic_law_system.load_save_data(config.get_value("traffic_law", "state", {}))
	var saved_positions: Array = config.get_value("characters", "world_positions", [])
	for i in range(mini(3, saved_positions.size())):
		if typeof(saved_positions[i]) == TYPE_VECTOR3:
			character_world_positions[i] = saved_positions[i]
	side_job_index = posmod(int(config.get_value("side_jobs", "index", side_job_index)), side_job_names.size())
	side_job_stage = clampi(int(config.get_value("side_jobs", "stage", 0)), 0, 1)
	side_job_completed = maxi(0, int(config.get_value("side_jobs", "completed", 0)))
	side_job_active = bool(config.get_value("side_jobs", "active", false))
	side_job_time_remaining = clampf(float(config.get_value("side_jobs", "time_remaining", 0.0)), 0.0, side_job_time_limit)
	if side_job_active and side_job_time_remaining <= 0.0:
		side_job_active = false
	var saved_steps: Array = config.get_value("story", "mission_steps", [])
	var saved_active: Array = config.get_value("story", "mission_active", [])
	var saved_completed: Array = config.get_value("story", "mission_completed", [])
	for i in range(3):
		if i < saved_steps.size():
			character_mission_steps[i] = clampi(int(saved_steps[i]), 0, 7 if i == 0 else 6)
		if i < saved_active.size():
			character_mission_active[i] = bool(saved_active[i]) and character_mission_steps[i] < (7 if i == 0 else 6)
		if i < saved_completed.size():
			character_mission_completed[i] = clampi(int(saved_completed[i]), 0, 7 if i == 0 else 6)

func _save_game_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("graphics", "quality", graphics_quality)
	config.set_value("garage", "paint_index", paint_index)
	config.set_value("garage", "paint_color", current_paint_color)
	config.set_value("garage", "finish_index", finish_index)
	config.set_value("garage", "rim_index", rim_index)
	config.set_value("garage", "selected_suv", selected_suv)
	config.set_value("garage", "bike_selected", bike_selected)
	config.set_value("garage", "spoiler_enabled", spoiler_enabled)
	config.set_value("garage", "engine_upgrade_level", engine_upgrade_level)
	config.set_value("garage", "fuel_efficiency_level", fuel_efficiency_level)
	config.set_value("garage", "headlights_enabled", headlights_enabled)
	config.set_value("controls", "steering_mode", steering_mode)
	config.set_value("audio", "master_volume", master_volume_linear)
	config.set_value("camera", "first_person", first_person_mode)
	config.set_value("characters", "selected", character_index)
	if is_instance_valid(player):
		character_world_positions[character_index] = player.global_position
	if is_instance_valid(protagonist_life_director):
		var life_positions: Array = protagonist_life_director.call("get_character_positions")
		for position_index in range(mini(character_world_positions.size(), life_positions.size())):
			character_world_positions[position_index] = life_positions[position_index]
	config.set_value("characters", "world_positions", character_world_positions)
	character_cash[character_index] = cash_balance
	config.set_value("characters", "cash_balances", character_cash)
	config.set_value("economy", "cash", cash_balance)
	config.set_value("property_portfolio", "state", property_portfolio.get_save_data())
	config.set_value("banking", "balance", bank_balance)
	config.set_value("player", "driving_skill_level", driving_skill_level)
	config.set_value("races", "state", race_system.get_save_data())
	config.set_value("collectibles", "state", collectible_system.get_save_data())
	config.set_value("businesses", "state", business_portfolio.get_save_data())
	config.set_value("economy", "water_bottles", water_bottles)
	config.set_value("economy", "snack_bars", snack_bars)
	config.set_value("vehicle", "fuel", fuel_level)
	config.set_value("vehicle", "fuel_grade", fuel_grade_index)
	config.set_value("vehicle", "condition", vehicle_condition)
	config.set_value("vehicle", "damage_state", vehicle_damage_model.get_save_data())
	config.set_value("gameplay", "cheat_codes_enabled", cheat_codes_enabled)
	config.set_value("world", "time_of_day", time_of_day)
	config.set_value("world", "rain_enabled", rain_enabled)
	config.set_value("world", "weather_mode", weather_mode)
	config.set_value("city", "pedestrian_dialogue_counts", pedestrian_dialogue_counts)
	config.set_value("city", "pedestrian_met", pedestrian_met)
	config.set_value("city", "pedestrian_relationships", pedestrian_relationships)
	config.set_value("city", "reputation", city_reputation)
	config.set_value("traffic_law", "state", traffic_law_system.get_save_data())
	config.set_value("side_jobs", "index", side_job_index)
	config.set_value("side_jobs", "stage", side_job_stage)
	config.set_value("side_jobs", "completed", side_job_completed)
	config.set_value("side_jobs", "active", side_job_active)
	config.set_value("side_jobs", "time_remaining", side_job_time_remaining)
	config.set_value("story", "mission_steps", character_mission_steps)
	config.set_value("story", "mission_active", character_mission_active)
	config.set_value("story", "mission_completed", character_mission_completed)
	var error := config.save("user://dhaka_velocity.cfg")
	if error != OK:
		push_warning("Could not save Dhaka Velocity settings: %s" % error_string(error))

func _mat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	return material


func _beveled_vehicle_body(parent: Node3D, size: Vector3, pos: Vector3, bevel: float) -> MeshInstance3D:
	# Extruded octagonal cross-section creates real chamfered body geometry,
	# replacing the single sharp-edged BoxMesh used by the first prototype.
	var half_x := size.x * 0.5
	var half_y := size.y * 0.5
	var half_z := size.z * 0.5
	var cut := minf(bevel, minf(half_x, half_y) * 0.35)
	var profile: Array[Vector2] = [
		Vector2(-half_x + cut, -half_y),
		Vector2(half_x - cut, -half_y),
		Vector2(half_x, -half_y + cut),
		Vector2(half_x, half_y - cut),
		Vector2(half_x - cut, half_y),
		Vector2(-half_x + cut, half_y),
		Vector2(-half_x, half_y - cut),
		Vector2(-half_x, -half_y + cut)
	]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var front_center := Vector3(0.0, 0.0, -half_z)
	var rear_center := Vector3(0.0, 0.0, half_z)
	for index in range(profile.size()):
		var current: Vector2 = profile[index]
		var next: Vector2 = profile[(index + 1) % profile.size()]
		var front_current := Vector3(current.x, current.y, -half_z)
		var front_next := Vector3(next.x, next.y, -half_z)
		var rear_current := Vector3(current.x, current.y, half_z)
		var rear_next := Vector3(next.x, next.y, half_z)
		# Front and rear caps are triangulated from their centre points.
		surface.add_vertex(front_center)
		surface.add_vertex(front_next)
		surface.add_vertex(front_current)
		surface.add_vertex(rear_center)
		surface.add_vertex(rear_current)
		surface.add_vertex(rear_next)
		# Each extruded chamfer/side is its own flat-shaded quad.
		surface.add_vertex(front_current)
		surface.add_vertex(front_next)
		surface.add_vertex(rear_next)
		surface.add_vertex(front_current)
		surface.add_vertex(rear_next)
		surface.add_vertex(rear_current)
	surface.generate_normals()
	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "Sculpted_Chamfered_Main_Body"
	body_mesh.mesh = surface.commit()
	body_mesh.position = pos
	body_mesh.material_override = _mat(paint_colors[paint_index])
	parent.add_child(body_mesh)
	return body_mesh


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = _mat(color)
	parent.add_child(node)
	return node


func _register_vehicle_damage_part(part_node: Node3D, part_key: String) -> void:
	if not is_instance_valid(part_node) or part_key.is_empty():
		return
	if not vehicle_damage_part_nodes.has(part_key):
		vehicle_damage_part_nodes[part_key] = []
	var registered: Array = vehicle_damage_part_nodes[part_key]
	if not registered.has(part_node):
		registered.append(part_node)


func _cache_imported_vehicle_damage_parts(imported_root: Node3D) -> void:
	if not is_instance_valid(imported_root):
		return
	for candidate in imported_root.find_children("*", "MeshInstance3D", true, false):
		var part_node := candidate as MeshInstance3D
		var part_name := String(part_node.name).to_lower()
		var local_position := car.to_local(part_node.global_position)
		var side_prefix := "driver_" if local_position.x < 0.0 else "passenger_"
		if part_name.contains("mirror"):
			_register_vehicle_damage_part(part_node, side_prefix + "mirror")
		elif part_name.contains("front side glass") or part_name.contains("rear side glass"):
			_register_vehicle_damage_part(part_node, side_prefix + "window")
		elif part_name == "windshield":
			_register_vehicle_damage_part(part_node, "front_windshield")
		elif part_name.contains("rear windshield"):
			_register_vehicle_damage_part(part_node, "rear_windshield")
		elif part_name.contains("led headlamp"):
			_register_vehicle_damage_part(part_node, "front_left_headlamp" if local_position.x < 0.0 else "front_right_headlamp")
		elif part_name.contains("rear led lamp"):
			_register_vehicle_damage_part(part_node, "rear_left_lamp" if local_position.x < 0.0 else "rear_right_lamp")
		elif part_name.contains("front bumper"):
			_register_vehicle_damage_part(part_node, "front_bumper")
		elif part_name.contains("rear bumper"):
			_register_vehicle_damage_part(part_node, "rear_bumper")

func _solid_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	_box(body, size, Vector3.ZERO, color)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)


func _city_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html(true)
	if city_material_cache.has(key):
		return city_material_cache[key] as StandardMaterial3D
	var material := _mat(color)
	material.roughness = 0.82
	material.metallic = 0.04
	material.metallic_specular = 0.32
	city_material_cache[key] = material
	return material


func _city_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh_key := str(size)
	var mesh := city_box_mesh_cache.get(mesh_key) as BoxMesh
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		city_box_mesh_cache[mesh_key] = mesh
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos
	node.material_override = _city_material(color)
	parent.add_child(node)
	return node


func _city_collision_box(parent: Node3D, collision_name: String, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = collision_name
	body.position = pos
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return body


func _city_solid_box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	_city_box(body, size, Vector3.ZERO, color)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)


func _city_road_surface(parent: Node3D, size: Vector3, pos: Vector3) -> void:
	# One shared shader adds fine asphalt grain without per-road texture memory.
	if city_road_material == null:
		var road_shader := load("res://Assets/Materials/road_asphalt.gdshader") as Shader
		if road_shader != null:
			city_road_material = ShaderMaterial.new()
			city_road_material.shader = road_shader
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)
	var mesh_key := "road_" + str(size)
	var road_mesh := city_box_mesh_cache.get(mesh_key) as BoxMesh
	if road_mesh == null:
		road_mesh = BoxMesh.new()
		road_mesh.size = size
		city_box_mesh_cache[mesh_key] = road_mesh
	var road_instance := MeshInstance3D.new()
	road_instance.mesh = road_mesh
	road_instance.material_override = city_road_material
	body.add_child(road_instance)
	var shape_key := str(size)
	var shape := city_road_shape_cache.get(shape_key) as BoxShape3D
	if shape == null:
		shape = BoxShape3D.new()
		shape.size = size
		city_road_shape_cache[shape_key] = shape
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


func _add_world_polygon_surface(node_name: String, points: PackedVector2Array, y_level: float, material: Material) -> MeshInstance3D:
	var polygon_indices := Geometry2D.triangulate_polygon(points)
	if polygon_indices.is_empty():
		push_error("Could not triangulate world polygon: %s" % node_name)
		return null
	var surface_tool := SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex_index in polygon_indices:
		var point: Vector2 = points[vertex_index]
		surface_tool.set_uv(Vector2(point.x / 120.0, point.y / 120.0))
		surface_tool.add_vertex(Vector3(point.x, y_level, point.y))
	surface_tool.generate_normals()
	var polygon_mesh := surface_tool.commit()
	var polygon_instance := MeshInstance3D.new()
	polygon_instance.name = node_name
	polygon_instance.mesh = polygon_mesh
	polygon_instance.material_override = material
	add_child(polygon_instance)
	return polygon_instance


func _add_world_landmass_collision(points: PackedVector2Array) -> void:
	var polygon_indices := Geometry2D.triangulate_polygon(points)
	if polygon_indices.is_empty():
		push_error("Could not triangulate world landmass collision")
		return
	var signed_area := 0.0
	for index in range(points.size()):
		var current: Vector2 = points[index]
		var next: Vector2 = points[(index + 1) % points.size()]
		signed_area += current.x * next.y - next.x * current.y
	var faces := PackedVector3Array()
	for triangle_offset in range(0, polygon_indices.size(), 3):
		var first: Vector2 = points[polygon_indices[triangle_offset]]
		var second: Vector2 = points[polygon_indices[triangle_offset + 1]]
		var third: Vector2 = points[polygon_indices[triangle_offset + 2]]
		# Keep the triangle front faces pointing upward for a stable floor collision.
		if signed_area > 0.0:
			var swap_point := second
			second = third
			third = swap_point
		faces.append(Vector3(first.x, 0.01, first.y))
		faces.append(Vector3(second.x, 0.01, second.y))
		faces.append(Vector3(third.x, 0.01, third.y))
	var landmass_body := StaticBody3D.new()
	landmass_body.name = "World_Landmass_Collision"
	add_child(landmass_body)
	var landmass_shape := ConcavePolygonShape3D.new()
	landmass_shape.set_faces(faces)
	var landmass_collision := CollisionShape3D.new()
	landmass_collision.name = "Landmass_Floor_Collision"
	landmass_collision.shape = landmass_shape
	landmass_body.add_child(landmass_collision)


func _mainland_height(x: float, z: float) -> float:
	# Sample the same terrain profile in local map coordinates after the mainland expansion.
	var local_x := x / MAINLAND_SCALE
	var local_z := z / MAINLAND_SCALE
	var broad := sin(local_x * 0.010 + local_z * 0.004) * 4.2 + cos(local_z * 0.013 - local_x * 0.003) * 3.4
	# Fine rolling undulations break up the broad hill forms without disturbing the city core.
	var micro_ridge := sin(local_x * 0.031 + cos(local_z * 0.023) * 1.7) * 0.82 + cos(local_z * 0.027 - local_x * 0.019) * 0.56
	broad += micro_ridge
	var ridge_a := exp(-pow((local_x + 285.0) / 105.0, 2.0)) * exp(-pow((local_z - 110.0) / 300.0, 2.0)) * 27.0
	var ridge_b := exp(-pow((local_x - 275.0) / 115.0, 2.0)) * exp(-pow((local_z + 170.0) / 250.0, 2.0)) * 20.0
	var southern_hills := exp(-pow((local_z - 390.0) / 130.0, 2.0)) * (7.0 + 5.0 * sin(local_x * 0.018))
	var foothills := maxf(ridge_a, ridge_b) + southern_hills
	var city_blend := smoothstep(145.0, 205.0, Vector2(x, z).length())
	return maxf(0.22, (broad + foothills) * city_blend + 0.22)


func _build_mainland_heightfield(coastline: PackedVector2Array) -> void:
	var terrain_mesh := ArrayMesh.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collision_faces := PackedVector3Array()
	var valid_vertices := 0
	var min_x := -540.0 * MAINLAND_SCALE
	var max_x := 520.0 * MAINLAND_SCALE
	var min_z := -700.0 * MAINLAND_SCALE
	var max_z := 540.0 * MAINLAND_SCALE
	var step := 20.0
	var columns := int(ceil((max_x - min_x) / step)) + 1
	var rows := int(ceil((max_z - min_z) / step)) + 1
	var points: Array[Vector3] = []
	var valid: Array[bool] = []
	for row in range(rows):
		for column in range(columns):
			var x := min_x + float(column) * step
			var z := min_z + float(row) * step
			var inside := Geometry2D.is_point_in_polygon(Vector2(x, z), coastline)
			var in_city_core := absf(x) < 174.0 and absf(z) < 174.0
			var ok := inside and not in_city_core
			valid.append(ok)
			var height := _mainland_height(x, z)
			points.append(Vector3(x, height, z))
	for row in range(rows - 1):
		for column in range(columns - 1):
			var a := row * columns + column
			var b := a + 1
			var c := a + columns
			var d := c + 1
			if not (valid[a] and valid[b] and valid[c] and valid[d]):
				continue
			for triangle in [[a, c, b], [b, c, d]]:
				var p0: Vector3 = points[triangle[0]]
				var p1: Vector3 = points[triangle[1]]
				var p2: Vector3 = points[triangle[2]]
				var face_normal := (p1 - p0).cross(p2 - p0).normalized()
				if face_normal.y < 0.0:
					var swap := p1
					p1 = p2
					p2 = swap
					face_normal = -face_normal
				var centre := (p0 + p1 + p2) / 3.0
				var shade := clampf((centre.y + 2.0) / 35.0, 0.0, 1.0)
				var terrain_color := Color(0.25, 0.34, 0.20).lerp(Color(0.48, 0.43, 0.30), shade * 0.72)
				if centre.y > 19.0:
					terrain_color = terrain_color.lerp(Color(0.37, 0.39, 0.34), 0.28)
				for vertex in [p0, p1, p2]:
					surface.set_normal(face_normal)
					surface.set_color(terrain_color)
					surface.set_uv(Vector2(vertex.x / 48.0, vertex.z / 48.0))
					surface.add_vertex(vertex)
					valid_vertices += 1
				collision_faces.append(p0)
				collision_faces.append(p1)
				collision_faces.append(p2)
	surface.generate_normals()
	terrain_mesh = surface.commit()
	var terrain_material := ShaderMaterial.new()
	terrain_material.shader = load("res://Assets/Materials/world_terrain.gdshader") as Shader
	var terrain_instance := MeshInstance3D.new()
	terrain_instance.name = "Mainland_Hills_And_Valleys"
	terrain_instance.mesh = terrain_mesh
	terrain_instance.material_override = terrain_material
	add_child(terrain_instance)
	var terrain_body := StaticBody3D.new()
	terrain_body.name = "Mainland_Terrain_Collision"
	add_child(terrain_body)
	var terrain_shape := ConcavePolygonShape3D.new()
	terrain_shape.set_faces(collision_faces)
	var terrain_collision := CollisionShape3D.new()
	terrain_collision.name = "Heightfield_Collision"
	terrain_collision.shape = terrain_shape
	terrain_body.add_child(terrain_collision)
	terrain_instance.set_meta("heightfield_vertex_count", valid_vertices)
	terrain_instance.set_meta("terrain_grid_step", step)
	terrain_instance.set_meta("mainland_scale", MAINLAND_SCALE)


func _build_mainland_forest_belts(coastline: PackedVector2Array) -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 4.2
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.5
	crown_mesh.height = 5.4
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color(0.24, 0.15, 0.09)
	var crown_material := StandardMaterial3D.new()
	crown_material.albedo_color = Color(0.12, 0.29, 0.16)
	crown_material.roughness = 1.0
	var trunk_multi := MultiMesh.new()
	trunk_multi.transform_format = MultiMesh.TRANSFORM_3D
	trunk_multi.mesh = trunk_mesh
	var crown_multi := MultiMesh.new()
	crown_multi.transform_format = MultiMesh.TRANSFORM_3D
	crown_multi.mesh = crown_mesh
	var tree_positions: Array[Vector3] = []
	for local_zone: Vector2 in [Vector2(-330.0, -300.0), Vector2(325.0, -340.0), Vector2(-360.0, 285.0), Vector2(300.0, 310.0), Vector2(20.0, 390.0), Vector2(-90.0, -510.0), Vector2(-455.0, -70.0), Vector2(450.0, 65.0)]:
		var zone := local_zone * MAINLAND_SCALE
		for index in range(56):
			var angle := float(index) * 2.399963
			var radius := (20.0 + float((index * 17) % 76)) * MAINLAND_SCALE
			var x: float = zone.x + cos(angle) * radius
			var z: float = zone.y + sin(angle) * radius
			if (absf(x) < 180.0 and absf(z) < 180.0) or not Geometry2D.is_point_in_polygon(Vector2(x, z), coastline):
				continue
			tree_positions.append(Vector3(x, _mainland_height(x, z), z))
	trunk_multi.instance_count = tree_positions.size()
	crown_multi.instance_count = tree_positions.size()
	for index in range(tree_positions.size()):
		var p: Vector3 = tree_positions[index]
		var scale := 0.78 + float((index * 13) % 8) * 0.075
		trunk_multi.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3(scale, scale, scale)), p + Vector3(0.0, 2.1 * scale, 0.0)))
		crown_multi.set_instance_transform(index, Transform3D(Basis.IDENTITY.scaled(Vector3(scale, scale, scale)), p + Vector3(0.0, 5.0 * scale, 0.0)))
	var trunks := MultiMeshInstance3D.new()
	trunks.name = "Mainland_Forest_Tree_Trunks"
	trunks.multimesh = trunk_multi
	trunks.material_override = trunk_material
	add_child(trunks)
	var crowns := MultiMeshInstance3D.new()
	crowns.name = "Mainland_Forest_Canopies"
	crowns.multimesh = crown_multi
	var foliage_shader := load("res://Assets/Materials/foliage_canopy.gdshader") as Shader
	if foliage_shader != null:
		var foliage_material := ShaderMaterial.new()
		foliage_material.shader = foliage_shader
		foliage_material.set_shader_parameter("wind_strength", [0.018, 0.032, 0.045][graphics_quality])
		foliage_material.set_shader_parameter("foliage_tint", Color(0.12, 0.29, 0.16))
		crowns.material_override = foliage_material
	else:
		crowns.material_override = crown_material
	add_child(crowns)
	trunks.set_meta("tree_count", tree_positions.size())
	crowns.set_meta("tree_count", tree_positions.size())


func _build_mainland_shrub_detail(coastline: PackedVector2Array) -> void:
	# Low shrubs add a second vegetation layer between grass and tree canopies.
	# Instances are visual-only and share one mesh/material to keep draw calls low.
	var shrub_mesh := SphereMesh.new()
	shrub_mesh.radius = 0.72
	shrub_mesh.height = 1.18
	shrub_mesh.radial_segments = 8
	shrub_mesh.rings = 4
	var shrub_material := StandardMaterial3D.new()
	shrub_material.albedo_color = Color(0.19, 0.31, 0.15)
	shrub_material.roughness = 1.0
	var shrub_multimesh := MultiMesh.new()
	shrub_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	shrub_multimesh.mesh = shrub_mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 6152026
	var transforms: Array[Transform3D] = []
	var attempts := 0
	while transforms.size() < 420 and attempts < 7000:
		attempts += 1
		var x := rng.randf_range(-1030.0, 1010.0)
		var z := rng.randf_range(-1370.0, 1250.0)
		var point := Vector2(x, z)
		if not Geometry2D.is_point_in_polygon(point, coastline):
			continue
		if point.length() < 255.0 or absf(x) < 23.0 or absf(z) < 23.0:
			continue
		# Keep the eastern river corridor, settlement yards and village access clear.
		var river_centre_x := (370.0 + 36.0 * sin((z / MAINLAND_SCALE) / 92.0)) * MAINLAND_SCALE
		if absf(x - river_centre_x) < 82.0:
			continue
		var near_settlement := false
		for village in [Vector2(20.0, -520.0), Vector2(400.0, 20.0), Vector2(0.0, 430.0), Vector2(-400.0, 0.0)]:
			if point.distance_to(village * MAINLAND_SCALE) < 105.0:
				near_settlement = true
				break
		if near_settlement:
			continue
		var size := rng.randf_range(0.68, 1.42)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(size * 1.25, size, size))
		transforms.append(Transform3D(basis, Vector3(x, _mainland_height(x, z) + 0.42 * size, z)))
	shrub_multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		shrub_multimesh.set_instance_transform(index, transforms[index])
	var shrubs := MultiMeshInstance3D.new()
	shrubs.name = "Mainland_Field_Shrub_Detail"
	shrubs.multimesh = shrub_multimesh
	shrubs.material_override = shrub_material
	shrubs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shrubs.visibility_range_end = 210.0
	shrubs.visibility_range_end_margin = 22.0
	shrubs.set_meta("shrub_clump_count", transforms.size())
	add_child(shrubs)


func _build_mainland_wetland_reeds(coastline: PackedVector2Array) -> void:
	# Reeds follow the irregular river banks and make the wetland transition legible.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for blade_index in range(3):
		var angle := float(blade_index) * TAU / 3.0
		var axis := Vector3(cos(angle), 0.0, sin(angle)) * 0.10
		var tip := Vector3(cos(angle + 0.3), 0.0, sin(angle + 0.3)) * 0.13
		var top := Vector3(tip.x, 1.35 + float(blade_index % 2) * 0.22, tip.z)
		for vertex in [-axis, axis, top]:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(vertex)
	var reed_mesh := surface.commit()
	var reed_material := StandardMaterial3D.new()
	reed_material.albedo_color = Color(0.42, 0.46, 0.22)
	reed_material.roughness = 1.0
	reed_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var reeds := MultiMesh.new()
	reeds.transform_format = MultiMesh.TRANSFORM_3D
	reeds.mesh = reed_mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 6152031
	var transforms: Array[Transform3D] = []
	for index in range(300):
		var z := rng.randf_range(-940.0, 930.0)
		var river_x := (370.0 + 36.0 * sin((z / MAINLAND_SCALE) / 92.0)) * MAINLAND_SCALE
		var bank_side := -1.0 if index % 2 == 0 else 1.0
		var x := river_x + bank_side * rng.randf_range(45.0, 73.0)
		var position_2d := Vector2(x, z)
		if not Geometry2D.is_point_in_polygon(position_2d, coastline):
			continue
		var size := rng.randf_range(0.72, 1.38)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(size, size, size))
		transforms.append(Transform3D(basis, Vector3(x, _mainland_height(x, z) + 0.04, z)))
	reeds.instance_count = transforms.size()
	for index in range(transforms.size()):
		reeds.set_instance_transform(index, transforms[index])
	var reed_instance := MultiMeshInstance3D.new()
	reed_instance.name = "Mainland_Riverbank_Reeds"
	reed_instance.multimesh = reeds
	reed_instance.material_override = reed_material
	reed_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reed_instance.visibility_range_end = 170.0
	reed_instance.set_meta("riverbank_reed_clumps", transforms.size())
	add_child(reed_instance)


func _build_mainland_grassland_detail(coastline: PackedVector2Array) -> void:
	# A single instanced mesh adds fine grass silhouettes across open fields without
	# creating hundreds of individual nodes or collision bodies on Android.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_material := StandardMaterial3D.new()
	blade_material.albedo_color = Color(0.30, 0.43, 0.19)
	blade_material.roughness = 0.98
	blade_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	blade_material.vertex_color_use_as_albedo = true
	var blade_colours: Array[Color] = [
		Color(0.22, 0.36, 0.13), Color(0.34, 0.46, 0.19), Color(0.43, 0.47, 0.22)
	]
	for blade_index in range(3):
		var angle := float(blade_index) * PI / 3.0
		var axis := Vector3(cos(angle), 0.0, sin(angle)) * 0.16
		var tip := Vector3(cos(angle + 0.38), 0.0, sin(angle + 0.38)) * 0.12
		var left := -axis
		var right := axis
		var top := Vector3(tip.x, 0.52 + float(blade_index % 2) * 0.14, tip.z)
		for vertex in [left, right, top, right, left, top]:
			surface.set_normal(Vector3.UP)
			surface.set_color(blade_colours[blade_index])
			surface.add_vertex(vertex)
	var grass_mesh := surface.commit()
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = grass_mesh
	var rng := RandomNumberGenerator.new()
	rng.seed = 617204
	var transforms: Array[Transform3D] = []
	var attempts := 0
	while transforms.size() < 850 and attempts < 9000:
		attempts += 1
		var x := rng.randf_range(-940.0, 920.0)
		var z := rng.randf_range(-1220.0, 930.0)
		var point := Vector2(x, z)
		if not Geometry2D.is_point_in_polygon(point, coastline):
			continue
		if point.length() < 205.0:
			continue
		# Leave the main rural roads, river corridor and village compounds clear.
		if absf(x) < 15.0 or absf(z) < 15.0:
			continue
		if x > 585.0 and x < 910.0 and z > -900.0 and z < 850.0:
			continue
		var near_village := false
		for village in [Vector2(36.0, -936.0), Vector2(720.0, 36.0), Vector2(0.0, 774.0), Vector2(-720.0, 0.0)]:
			if point.distance_to(village) < 66.0:
				near_village = true
				break
		if near_village:
			continue
		var height := _mainland_height(x, z)
		var scale_value := rng.randf_range(0.72, 1.38)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(scale_value, scale_value, scale_value))
		transforms.append(Transform3D(basis, Vector3(x, height + 0.02, z)))
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var grass_instance := MultiMeshInstance3D.new()
	grass_instance.name = "Mainland_Grassland_Detail"
	grass_instance.multimesh = multimesh
	grass_instance.material_override = blade_material
	grass_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass_instance.visibility_range_end = 190.0
	grass_instance.visibility_range_end_margin = 18.0
	grass_instance.set_meta("grass_clump_count", transforms.size())
	grass_instance.set_meta("single_draw_call_detail", true)
	add_child(grass_instance)


func _build_mainland_rural_roads_and_settlements(coastline: PackedVector2Array) -> void:
	# One combined road mesh and one collision body keep the Android scene lightweight.
	var rural_routes: Array[Dictionary] = [
		{"name": "NORTH_RURAL_LINK", "points": PackedVector2Array([Vector2(0.0, -125.0), Vector2(-25.0, -320.0), Vector2(35.0, -480.0), Vector2(0.0, -680.0), Vector2(45.0, -850.0), Vector2(0.0, -1060.0)])},
		{"name": "EAST_RURAL_LINK", "points": PackedVector2Array([Vector2(125.0, 0.0), Vector2(320.0, -20.0), Vector2(480.0, 35.0), Vector2(650.0, 0.0), Vector2(820.0, 25.0)])},
		{"name": "SOUTH_RURAL_LINK", "points": PackedVector2Array([Vector2(0.0, 125.0), Vector2(35.0, 320.0), Vector2(-35.0, 480.0), Vector2(20.0, 650.0), Vector2(0.0, 830.0)])},
		{"name": "WEST_RURAL_LINK", "points": PackedVector2Array([Vector2(-125.0, 0.0), Vector2(-320.0, 35.0), Vector2(-480.0, -25.0), Vector2(-650.0, 20.0), Vector2(-830.0, 0.0)])}
	]
	var network := Node3D.new()
	network.name = "Mainland_Rural_Road_Network"
	network.add_to_group("mainland_rural_road_network")
	add_child(network)
	var road_surface := SurfaceTool.new()
	road_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_marking_surface := SurfaceTool.new()
	road_marking_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_collision_faces := PackedVector3Array()
	var road_segment_count := 0
	var road_dash_count := 0
	var road_edge_segment_count := 0
	var road_segments_skipped_for_bridge := 0
	for route: Dictionary in rural_routes:
		var route_points: PackedVector2Array = route["points"]
		for point_index in range(route_points.size() - 1):
			var route_start: Vector2 = route_points[point_index] * MAINLAND_SCALE
			var route_end: Vector2 = route_points[point_index + 1] * MAINLAND_SCALE
			var route_delta := route_end - route_start
			var segment_count := maxi(1, int(ceil(route_delta.length() / 18.0)))
			for segment_index in range(segment_count):
				var t0 := float(segment_index) / float(segment_count)
				var t1 := float(segment_index + 1) / float(segment_count)
				var start_point := route_start.lerp(route_end, t0)
				var end_point := route_start.lerp(route_end, t1)
				if not Geometry2D.is_point_in_polygon(start_point, coastline) or not Geometry2D.is_point_in_polygon(end_point, coastline):
					continue
				var segment_midpoint := (start_point + end_point) * 0.5
				if segment_midpoint.x >= 500.0 and segment_midpoint.x <= 920.0 and segment_midpoint.y >= -70.0 and segment_midpoint.y <= 75.0:
					road_segments_skipped_for_bridge += 1
					continue
				var direction := end_point - start_point
				var side_offset := Vector2(-direction.y, direction.x).normalized() * 3.6
				var a2 := start_point + side_offset
				var b2 := start_point - side_offset
				var c2 := end_point + side_offset
				var d2 := end_point - side_offset
				var a := Vector3(a2.x, _mainland_height(a2.x, a2.y) + 0.14, a2.y)
				var b := Vector3(b2.x, _mainland_height(b2.x, b2.y) + 0.14, b2.y)
				var c := Vector3(c2.x, _mainland_height(c2.x, c2.y) + 0.14, c2.y)
				var d := Vector3(d2.x, _mainland_height(d2.x, d2.y) + 0.14, d2.y)
				for vertex in [a, c, b, b, c, d]:
					road_surface.set_uv(Vector2(vertex.x / 20.0, vertex.z / 20.0))
					road_surface.add_vertex(vertex)
				road_collision_faces.append_array(PackedVector3Array([a, c, b, b, c, d]))
				var road_normal: Vector2 = Vector2(-direction.y, direction.x).normalized()
				for edge_side in [-1.0, 1.0]:
					var edge_start: Vector2 = start_point + road_normal * 3.22 * edge_side
					var edge_end: Vector2 = end_point + road_normal * 3.22 * edge_side
					var edge_half_width: Vector2 = road_normal * 0.055
					var edge_a2: Vector2 = edge_start - edge_half_width
					var edge_b2: Vector2 = edge_start + edge_half_width
					var edge_c2: Vector2 = edge_end - edge_half_width
					var edge_d2: Vector2 = edge_end + edge_half_width
					var edge_a: Vector3 = Vector3(edge_a2.x, _mainland_height(edge_a2.x, edge_a2.y) + 0.19, edge_a2.y)
					var edge_b: Vector3 = Vector3(edge_b2.x, _mainland_height(edge_b2.x, edge_b2.y) + 0.19, edge_b2.y)
					var edge_c: Vector3 = Vector3(edge_c2.x, _mainland_height(edge_c2.x, edge_c2.y) + 0.19, edge_c2.y)
					var edge_d: Vector3 = Vector3(edge_d2.x, _mainland_height(edge_d2.x, edge_d2.y) + 0.19, edge_d2.y)
					for line_vertex in [edge_a, edge_c, edge_b, edge_b, edge_c, edge_d]:
						road_marking_surface.set_uv(Vector2(line_vertex.x / 12.0, line_vertex.z / 12.0))
						road_marking_surface.add_vertex(line_vertex)
					road_edge_segment_count += 1
				if direction.length() > 0.1:
					var dash_start: Vector2 = start_point.lerp(end_point, 0.18)
					var dash_end: Vector2 = start_point.lerp(end_point, 0.82)
					var dash_half_width: Vector2 = road_normal * 0.075
					var dash_a2: Vector2 = dash_start - dash_half_width
					var dash_b2: Vector2 = dash_start + dash_half_width
					var dash_c2: Vector2 = dash_end - dash_half_width
					var dash_d2: Vector2 = dash_end + dash_half_width
					var dash_a: Vector3 = Vector3(dash_a2.x, _mainland_height(dash_a2.x, dash_a2.y) + 0.19, dash_a2.y)
					var dash_b: Vector3 = Vector3(dash_b2.x, _mainland_height(dash_b2.x, dash_b2.y) + 0.19, dash_b2.y)
					var dash_c: Vector3 = Vector3(dash_c2.x, _mainland_height(dash_c2.x, dash_c2.y) + 0.19, dash_c2.y)
					var dash_d: Vector3 = Vector3(dash_d2.x, _mainland_height(dash_d2.x, dash_d2.y) + 0.19, dash_d2.y)
					for line_vertex in [dash_a, dash_c, dash_b, dash_b, dash_c, dash_d]:
						road_marking_surface.set_uv(Vector2(line_vertex.x / 8.0, line_vertex.z / 8.0))
						road_marking_surface.add_vertex(line_vertex)
					road_dash_count += 1
				road_segment_count += 1
	road_surface.generate_normals()
	var road_mesh_instance := MeshInstance3D.new()
	road_mesh_instance.name = "Rural_Road_Surface"
	road_mesh_instance.mesh = road_surface.commit()
	if city_road_material == null:
		var road_shader := load("res://Assets/Materials/road_asphalt.gdshader") as Shader
		if road_shader != null:
			city_road_material = ShaderMaterial.new()
			city_road_material.shader = road_shader
	road_mesh_instance.material_override = city_road_material
	network.add_child(road_mesh_instance)
	road_marking_surface.generate_normals()
	var road_markings := MeshInstance3D.new()
	road_markings.name = "Rural_Road_Markings"
	road_markings.mesh = road_marking_surface.commit()
	var marking_material := StandardMaterial3D.new()
	marking_material.albedo_color = Color(0.88, 0.84, 0.68)
	marking_material.roughness = 0.78
	marking_material.metallic = 0.0
	road_markings.material_override = marking_material
	road_markings.set_meta("centre_dash_count", road_dash_count)
	road_markings.set_meta("edge_line_segment_count", road_edge_segment_count)
	network.add_child(road_markings)
	var road_body := StaticBody3D.new()
	road_body.name = "Mainland_Rural_Road_Collision"
	var road_shape := ConcavePolygonShape3D.new()
	road_shape.set_faces(road_collision_faces)
	var road_collision := CollisionShape3D.new()
	road_collision.name = "Road_Collision"
	road_collision.shape = road_shape
	road_body.add_child(road_collision)
	network.add_child(road_body)
	# Place authored distribution poles along the rural road corridors, offset from the road edge.
	for route: Dictionary in rural_routes:
		var pole_route_points: PackedVector2Array = route["points"]
		for pole_index in range(1, pole_route_points.size() - 1):
			var pole_position_2d := pole_route_points[pole_index] * MAINLAND_SCALE + Vector2(8.0, 0.0)
			if Geometry2D.is_point_in_polygon(pole_position_2d, coastline):
				var pole_height := _mainland_height(pole_position_2d.x, pole_position_2d.y)
				_instantiate_world_asset("Dhaka_Utility_Pole", network, Vector3(pole_position_2d.x, pole_height, pole_position_2d.y))
	# Reflective warning signs mark the approaches to each rural settlement.
	var road_sign_sites: Array[Vector2] = [Vector2(40.0, -478.0), Vector2(478.0, 40.0), Vector2(-40.0, 428.0), Vector2(-398.0, -5.0)]
	for sign_index in range(road_sign_sites.size()):
		var sign_position_2d := road_sign_sites[sign_index] * MAINLAND_SCALE
		if not Geometry2D.is_point_in_polygon(sign_position_2d, coastline):
			continue
		var sign_ground_y := _mainland_height(sign_position_2d.x, sign_position_2d.y)
		var road_sign := _instantiate_world_asset("Dhaka_Rural_Road_Sign", network, Vector3(sign_position_2d.x, sign_ground_y, sign_position_2d.y))
		if is_instance_valid(road_sign):
			road_sign.rotation.y = float(sign_index) * PI * 0.5
			var sign_body := StaticBody3D.new()
			sign_body.name = "Road_Sign_Collision"
			var sign_collision := CollisionShape3D.new()
			var sign_shape := CylinderShape3D.new()
			sign_shape.radius = 0.10
			sign_shape.height = 3.2
			sign_collision.shape = sign_shape
			sign_collision.position.y = 1.6
			sign_body.add_child(sign_collision)
			road_sign.add_child(sign_body)
	network.set_meta("road_segment_count", road_segment_count)
	network.set_meta("road_corridor_count", rural_routes.size())
	network.set_meta("road_segments_skipped_for_bridge", road_segments_skipped_for_bridge)
	network.set_meta("road_dash_count", road_dash_count)
	network.set_meta("road_edge_segment_count", road_edge_segment_count)

	# Small roadside settlements are part of the existing mainland, not separate regions.
	var settlement_sites: Array[Dictionary] = [
		{"name": "NORTH_RIVER_VILLAGE", "position": Vector2(20.0, -520.0)},
		{"name": "EAST_FIELD_VILLAGE", "position": Vector2(400.0, 20.0)},
		{"name": "SOUTH_MARKET_VILLAGE", "position": Vector2(0.0, 430.0)},
		{"name": "WEST_HILL_VILLAGE", "position": Vector2(-400.0, 0.0)}
	]
	var civic_asset_names: Array[String] = [
		"Dhaka_Rural_Community_Hall", "Dhaka_Community_Clinic",
		"Dhaka_Rural_School", "Dhaka_Rural_Police_Post"
	]
	var house_palette: Array[Color] = [
		Color(0.72, 0.62, 0.46),
		Color(0.62, 0.69, 0.57),
		Color(0.70, 0.67, 0.58),
		Color(0.58, 0.64, 0.68)
	]
	var house_offsets: Array[Vector2] = [
		Vector2(-20.0, -13.0), Vector2(0.0, -18.0), Vector2(20.0, -10.0),
		Vector2(-17.0, 12.0), Vector2(5.0, 15.0)
	]
	for site_index in range(settlement_sites.size()):
		var site: Dictionary = settlement_sites[site_index]
		var site_position: Vector2 = site["position"] * MAINLAND_SCALE
		if not Geometry2D.is_point_in_polygon(site_position, coastline):
			continue
		var settlement := Node3D.new()
		settlement.name = "Rural_Settlement_%02d" % (site_index + 1)
		settlement.position = Vector3(site_position.x, 0.0, site_position.y)
		settlement.add_to_group("mainland_rural_settlement")
		settlement.set_meta("settlement_name", String(site["name"]))
		settlement.set_meta("house_count", house_offsets.size())
		add_child(settlement)
		var ground_y := _mainland_height(site_position.x, site_position.y)
		_city_solid_box(settlement, Vector3(86.0, 0.18, 86.0), Vector3(0.0, ground_y - 0.04, 0.0), Color(0.36, 0.34, 0.25))
		for house_index in range(house_offsets.size()):
			var offset: Vector2 = house_offsets[house_index]
			var world_x := site_position.x + offset.x
			var world_z := site_position.y + offset.y
			var house_y := _mainland_height(world_x, world_z)
			var house := StaticBody3D.new()
			house.name = "Village_House_%02d" % (house_index + 1)
			house.position = Vector3(offset.x, house_y, offset.y)
			settlement.add_child(house)
			# The authored visual model still uses a lightweight box collision proxy on the house body.
			var house_collision := CollisionShape3D.new()
			var house_collision_shape := BoxShape3D.new()
			house_collision_shape.size = Vector3(9.0, 4.8, 8.0)
			house_collision.shape = house_collision_shape
			house_collision.position.y = 2.4
			house.add_child(house_collision)
			var facade := house_palette[(site_index + house_index) % house_palette.size()]
			var old_house_meshes: Array = house.find_children("*", "MeshInstance3D", true, false)
			var authored_house := _instantiate_world_asset("Dhaka_Rural_House", house, Vector3.ZERO, Vector3(0.90, 0.80, 0.89))
			if authored_house != null:
				for old_house_mesh in old_house_meshes:
					(old_house_mesh as MeshInstance3D).visible = false
			else:
				_city_box(house, Vector3(9.0, 4.8, 8.0), Vector3(0.0, 2.4, 0.0), facade)
				_city_box(house, Vector3(9.6, 0.42, 8.6), Vector3(0.0, 4.95, 0.0), Color(0.28, 0.22, 0.18))
				_city_box(house, Vector3(1.35, 2.2, 0.14), Vector3(0.0, 1.1, -4.08), Color(0.20, 0.15, 0.11))
				for window_x in [-2.7, 2.7]:
					_city_box(house, Vector3(1.35, 1.05, 0.12), Vector3(window_x, 2.55, -4.1), Color(0.12, 0.25, 0.31))
			house.set_meta("rural_house", true)
		for tree_index in range(7):
			var tree_angle := float(tree_index) * TAU / 7.0
			var tree_offset := Vector2(cos(tree_angle), sin(tree_angle)) * 44.0
			var tree_x := site_position.x + tree_offset.x
			var tree_z := site_position.y + tree_offset.y
			if Geometry2D.is_point_in_polygon(Vector2(tree_x, tree_z), coastline):
				_build_city_tree(settlement, Vector3(tree_offset.x, _mainland_height(tree_x, tree_z), tree_offset.y), 0.9 + float(tree_index % 3) * 0.12)
		if site_index == 2:
			var market_world_x := site_position.x + 24.0
			var market_world_z := site_position.y - 24.0
			var market_ground_y := _mainland_height(market_world_x, market_world_z)
			_instantiate_world_asset("Dhaka_Market_Stall", settlement, Vector3(24.0, market_ground_y, -24.0))
			_instantiate_world_asset("Dhaka_Roadside_Tea_Stall", settlement, Vector3(-27.0, _mainland_height(site_position.x - 27.0, site_position.y - 24.0), -24.0), Vector3(0.78, 0.78, 0.78))
		if site_index == 0:
			# A dedicated neighbourhood mosque gives the north river village a recognisable civic skyline.
			var mosque := _instantiate_world_asset("Dhaka_Neighbourhood_Mosque", settlement, Vector3(30.0, _mainland_height(site_position.x + 30.0, site_position.y - 30.0), -30.0), Vector3(0.52, 0.52, 0.52))
			if is_instance_valid(mosque):
				mosque.set_meta("rural_civic_landmark", "neighbourhood_mosque")
				var mosque_collision := StaticBody3D.new()
				var mosque_shape := CollisionShape3D.new()
				var mosque_box := BoxShape3D.new()
				mosque_box.size = Vector3(12.0, 8.0, 10.0)
				mosque_shape.shape = mosque_box
				mosque_shape.position.y = 4.0
				mosque_collision.add_child(mosque_shape)
				mosque.add_child(mosque_collision)
		# Each existing rural settlement now receives a distinct civic landmark, spaced beyond the homes.
		var civic_world_z := site_position.y + 30.0
		var civic_ground_y := _mainland_height(site_position.x, civic_world_z)
		var civic_asset := _instantiate_world_asset(civic_asset_names[site_index], settlement, Vector3(0.0, civic_ground_y, 30.0))
		if is_instance_valid(civic_asset):
			civic_asset.set_meta("settlement_civic_landmark", true)
			var civic_body := StaticBody3D.new()
			civic_body.name = "Civic_Building_Collision"
			var civic_collision := CollisionShape3D.new()
			var civic_shape := BoxShape3D.new()
			civic_shape.size = Vector3(16.0, 9.0, 12.0)
			civic_collision.shape = civic_shape
			civic_collision.position.y = 4.5
			civic_body.add_child(civic_collision)
			civic_asset.add_child(civic_body)
		settlement.set_meta("built_house_count", house_offsets.size())

	# A full authored fuel stop anchors the western arterial and gives long drives a service destination.
	var fuel_station_root := Node3D.new()
	fuel_station_root.name = "Mainland_Western_Fuel_Station"
	var fuel_x := -218.0 * MAINLAND_SCALE
	var fuel_z := -24.0 * MAINLAND_SCALE
	fuel_station_root.position = Vector3(fuel_x, _mainland_height(fuel_x, fuel_z), fuel_z)
	fuel_station_root.add_to_group("mainland_service_landmark")
	add_child(fuel_station_root)
	var fuel_asset := _instantiate_world_asset("Dhaka_Fuel_Station", fuel_station_root, Vector3.ZERO, Vector3(0.82, 0.82, 0.82))
	if is_instance_valid(fuel_asset):
		fuel_asset.set_meta("service_landmark", "fuel_station")
		var fuel_collision_body := StaticBody3D.new()
		var fuel_collision := CollisionShape3D.new()
		var fuel_shape := BoxShape3D.new()
		fuel_shape.size = Vector3(28.0, 7.0, 23.0)
		fuel_collision.shape = fuel_shape
		fuel_collision.position.y = 3.5
		fuel_collision_body.add_child(fuel_collision)
		fuel_station_root.add_child(fuel_collision_body)


func _add_mainland_bridge_segment(parent: Node3D, segment_name: String, start_point: Vector3, end_point: Vector3, width: float, asphalt_material: Material) -> StaticBody3D:
	var delta := end_point - start_point
	var horizontal_length := Vector2(delta.x, delta.z).length()
	var segment_length := delta.length()
	var yaw := -atan2(delta.z, delta.x)
	var slope := atan2(delta.y, maxf(horizontal_length, 0.001))
	var bridge_body := StaticBody3D.new()
	bridge_body.name = segment_name
	bridge_body.position = (start_point + end_point) * 0.5 - Vector3(0.0, 0.38, 0.0)
	bridge_body.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, slope)
	bridge_body.add_to_group("mainland_river_bridge_collision")
	parent.add_child(bridge_body)
	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(segment_length, 0.76, width)
	var deck_instance := MeshInstance3D.new()
	deck_instance.name = "Asphalt_Deck"
	deck_instance.mesh = deck_mesh
	deck_instance.material_override = asphalt_material
	bridge_body.add_child(deck_instance)
	var deck_collision := CollisionShape3D.new()
	deck_collision.name = "Deck_Collision"
	var deck_shape := BoxShape3D.new()
	deck_shape.size = deck_mesh.size
	deck_collision.shape = deck_shape
	bridge_body.add_child(deck_collision)
	bridge_body.set_meta("deck_length", segment_length)
	bridge_body.set_meta("driveable", true)
	return bridge_body


func _build_mainland_river_bridge() -> void:
	var bridge := Node3D.new()
	bridge.name = "Mainland_River_Bridge"
	bridge.add_to_group("mainland_river_bridge")
	add_child(bridge)
	if city_road_material == null:
		var road_shader := load("res://Assets/Materials/road_asphalt.gdshader") as Shader
		if road_shader != null:
			city_road_material = ShaderMaterial.new()
			city_road_material.shader = road_shader
	var river_level := _mainland_height(700.0, 10.0) + 0.32
	var deck_top := river_level + 5.6
	var west_ground := _mainland_height(520.0, -30.0) + 0.16
	var east_ground := _mainland_height(900.0, 58.0) + 0.16
	var west_start := Vector3(520.0, west_ground, -30.0)
	var west_bank := Vector3(640.0, deck_top, -8.0)
	var east_bank := Vector3(780.0, deck_top, 38.0)
	var east_end := Vector3(900.0, east_ground, 58.0)
	_add_mainland_bridge_segment(bridge, "Bridge_West_Approach", west_start, west_bank, 13.5, city_road_material)
	var deck := _add_mainland_bridge_segment(bridge, "Bridge_Road_Deck", west_bank, east_bank, 13.5, city_road_material)
	_add_mainland_bridge_segment(bridge, "Bridge_East_Approach", east_bank, east_end, 13.5, city_road_material)
	var deck_delta := east_bank - west_bank
	var deck_yaw := -atan2(deck_delta.z, deck_delta.x)
	var deck_basis := Basis(Vector3.UP, deck_yaw)
	var deck_centre := (west_bank + east_bank) * 0.5
	for side in [-1.0, 1.0]:
		var rail := StaticBody3D.new()
		rail.name = "Bridge_Parapet_%s" % ("Left" if side < 0.0 else "Right")
		var side_offset := deck_basis * Vector3(0.0, 0.0, side * 7.05)
		rail.position = deck_centre + side_offset + Vector3(0.0, 0.58, 0.0)
		rail.basis = deck_basis
		bridge.add_child(rail)
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(deck_delta.length(), 1.16, 0.48)
		var rail_instance := MeshInstance3D.new()
		rail_instance.mesh = rail_mesh
		rail_instance.material_override = _city_material(Color(0.42, 0.44, 0.43))
		rail.add_child(rail_instance)
		var rail_collision := CollisionShape3D.new()
		var rail_shape := BoxShape3D.new()
		rail_shape.size = rail_mesh.size
		rail_collision.shape = rail_shape
		rail.add_child(rail_collision)
	for pier_t in [0.32, 0.68]:
		var pier_position := west_bank.lerp(east_bank, pier_t)
		var pier_ground := _mainland_height(pier_position.x, pier_position.z)
		var pier_height := maxf(1.0, deck_top - pier_ground - 0.76)
		_city_solid_box(bridge, Vector3(3.2, pier_height, 9.0), Vector3(pier_position.x, pier_ground + pier_height * 0.5, pier_position.z), Color(0.43, 0.45, 0.44))

	# Lightweight bridge engineering details: longitudinal girders and cross diaphragms.
	var superstructure := Node3D.new()
	superstructure.name = "Bridge_Superstructure"
	bridge.add_child(superstructure)
	var girder_material := StandardMaterial3D.new()
	girder_material.albedo_color = Color(0.31, 0.34, 0.35)
	girder_material.metallic = 0.42
	girder_material.roughness = 0.72
	for side in [-1.0, 1.0]:
		var girder_mesh := BoxMesh.new()
		girder_mesh.size = Vector3(deck_delta.length(), 1.05, 0.58)
		var girder := MeshInstance3D.new()
		girder.name = "Longitudinal_Steel_Girder"
		girder.mesh = girder_mesh
		girder.material_override = girder_material
		girder.position = deck_centre + deck_basis * Vector3(0.0, -1.12, side * 5.85)
		girder.basis = deck_basis
		superstructure.add_child(girder)
	for cross_index in range(9):
		var cross_x := lerpf(-deck_delta.length() * 0.43, deck_delta.length() * 0.43, float(cross_index) / 8.0)
		var cross_mesh := BoxMesh.new()
		cross_mesh.size = Vector3(0.48, 0.62, 11.6)
		var cross_beam := MeshInstance3D.new()
		cross_beam.name = "Cross_Diaphragm_%02d" % cross_index
		cross_beam.mesh = cross_mesh
		cross_beam.material_override = girder_material
		cross_beam.position = deck_centre + deck_basis * Vector3(cross_x, -0.78, 0.0)
		cross_beam.basis = deck_basis
		superstructure.add_child(cross_beam)

	# Dashed centreline and edge guidance are separated visual meshes, not extra collision.
	var markings := Node3D.new()
	markings.name = "Bridge_Lane_Markings"
	markings.position = deck_centre
	markings.basis = deck_basis
	bridge.add_child(markings)
	var marking_material := StandardMaterial3D.new()
	marking_material.albedo_color = Color(0.92, 0.88, 0.68)
	marking_material.roughness = 0.82
	var dash_count := int(floor(deck_delta.length() / 12.0))
	for dash_index in range(dash_count):
		var dash_mesh := BoxMesh.new()
		dash_mesh.size = Vector3(5.4, 0.035, 0.20)
		var dash := MeshInstance3D.new()
		dash.name = "Centreline_Dash_%02d" % dash_index
		dash.mesh = dash_mesh
		dash.material_override = marking_material
		dash.position = Vector3(-deck_delta.length() * 0.46 + float(dash_index) * 12.0, 0.405, 0.0)
		markings.add_child(dash)
	for side in [-1.0, 1.0]:
		var edge_mesh := BoxMesh.new()
		edge_mesh.size = Vector3(deck_delta.length() - 2.0, 0.035, 0.14)
		var edge_line := MeshInstance3D.new()
		edge_line.name = "Edge_Line"
		edge_line.mesh = edge_mesh
		edge_line.material_override = marking_material
		edge_line.position = Vector3(0.0, 0.405, side * 5.35)
		markings.add_child(edge_line)

	# Small retroreflective studs improve bridge edge readability without costly realtime lights.
	var reflector_material := StandardMaterial3D.new()
	reflector_material.albedo_color = Color(0.95, 0.72, 0.24)
	reflector_material.metallic = 0.18
	reflector_material.emission_enabled = true
	reflector_material.emission = Color(0.95, 0.48, 0.08)
	reflector_material.emission_energy_multiplier = 0.45
	var reflectors := Node3D.new()
	reflectors.name = "Bridge_Reflectors"
	bridge.add_child(reflectors)
	for side in [-1.0, 1.0]:
		for reflector_index in range(14):
			var reflector := MeshInstance3D.new()
			reflector.name = "Parapet_Reflector_%s_%02d" % ["L" if side < 0.0 else "R", reflector_index]
			var reflector_mesh := BoxMesh.new()
			reflector_mesh.size = Vector3(0.42, 0.16, 0.10)
			reflector.mesh = reflector_mesh
			reflector.material_override = reflector_material
			var local_x := lerpf(-deck_delta.length() * 0.46, deck_delta.length() * 0.46, float(reflector_index) / 13.0)
			reflector.position = deck_centre + deck_basis * Vector3(local_x, 0.66, side * 6.82)
			reflectors.add_child(reflector)

	# Four restrained mast lights use emissive fixtures; no extra dynamic light sources.
	var mast_material := StandardMaterial3D.new()
	mast_material.albedo_color = Color(0.16, 0.19, 0.21)
	mast_material.metallic = 0.58
	var lamp_material := StandardMaterial3D.new()
	lamp_material.albedo_color = Color(0.78, 0.88, 0.96)
	lamp_material.emission_enabled = true
	lamp_material.emission = Color(0.62, 0.78, 1.0)
	lamp_material.emission_energy_multiplier = 1.35
	var bridge_lighting := Node3D.new()
	bridge_lighting.name = "Bridge_Lighting_Masts"
	bridge.add_child(bridge_lighting)
	for mast_index in range(4):
		var local_x := lerpf(-deck_delta.length() * 0.36, deck_delta.length() * 0.36, float(mast_index) / 3.0)
		for side in [-1.0, 1.0]:
			var mast := MeshInstance3D.new()
			mast.name = "Light_Mast_%02d_%s" % [mast_index, "L" if side < 0.0 else "R"]
			var mast_mesh := CylinderMesh.new()
			mast_mesh.top_radius = 0.075
			mast_mesh.bottom_radius = 0.11
			mast_mesh.height = 3.8
			mast.mesh = mast_mesh
			mast.material_override = mast_material
			mast.position = deck_centre + deck_basis * Vector3(local_x, 2.28, side * 6.55)
			bridge_lighting.add_child(mast)
			var lamp := MeshInstance3D.new()
			lamp.name = "Emissive_Lamp"
			var lamp_mesh := BoxMesh.new()
			lamp_mesh.size = Vector3(0.9, 0.18, 0.42)
			lamp.mesh = lamp_mesh
			lamp.material_override = lamp_material
			lamp.position = mast.position + Vector3(0.0, 1.95, 0.0)
			bridge_lighting.add_child(lamp)

	bridge.set_meta("deck_height", deck_top)
	bridge.set_meta("river_level", river_level)
	bridge.set_meta("pier_count", 2)
	bridge.set_meta("bridge_span_length", deck_delta.length())
	bridge.set_meta("replaces_low_road_segments", true)


func _add_mainland_waterway(points: PackedVector2Array, material: Material, instance_name: String = "Mainland_Meandering_River", surface_height_offset: float = 0.32) -> MeshInstance3D:
	var indices := Geometry2D.triangulate_polygon(points)
	if indices.is_empty():
		push_error("Could not triangulate mainland waterway")
		return null
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		var point: Vector2 = points[index]
		var water_height := _mainland_height(point.x, point.y) + surface_height_offset
		surface.set_uv(Vector2(point.x / 18.0, point.y / 18.0))
		surface.add_vertex(Vector3(point.x, water_height, point.y))
	surface.generate_normals()
	var instance := MeshInstance3D.new()
	instance.name = instance_name
	instance.mesh = surface.commit()
	instance.material_override = material
	add_child(instance)
	return instance


func _build_mainland_river_and_wetlands() -> void:
	var river_points := PackedVector2Array([
		Vector2(370.0, -470.0), Vector2(405.0, -420.0), Vector2(382.0, -350.0),
		Vector2(425.0, -280.0), Vector2(388.0, -205.0), Vector2(430.0, -125.0),
		Vector2(392.0, -45.0), Vector2(420.0, 35.0), Vector2(365.0, 105.0),
		Vector2(395.0, 175.0), Vector2(340.0, 245.0), Vector2(360.0, 315.0),
		Vector2(300.0, 375.0), Vector2(330.0, 425.0), Vector2(285.0, 420.0),
		Vector2(290.0, 365.0), Vector2(310.0, 300.0), Vector2(292.0, 245.0),
		Vector2(345.0, 175.0), Vector2(310.0, 105.0), Vector2(365.0, 35.0),
		Vector2(338.0, -45.0), Vector2(375.0, -125.0), Vector2(340.0, -205.0),
		Vector2(378.0, -280.0), Vector2(340.0, -350.0), Vector2(365.0, -420.0)
	])
	var river_material := ShaderMaterial.new()
	river_material.shader = load("res://Assets/Materials/river_water.gdshader") as Shader
	river_material.set_shader_parameter("deep_color", Color(0.025, 0.15, 0.22, 0.94))
	river_material.set_shader_parameter("shallow_color", Color(0.08, 0.34, 0.38, 0.94))
	for point_index in range(river_points.size()):
		river_points[point_index] *= MAINLAND_SCALE
	var river_centre := Vector2.ZERO
	for river_point in river_points:
		river_centre += river_point
	river_centre /= float(river_points.size())
	var river_banks := PackedVector2Array()
	for river_point in river_points:
		river_banks.append(river_centre + (river_point - river_centre) * 1.075)
	var bank_material := StandardMaterial3D.new()
	bank_material.albedo_color = Color(0.25, 0.27, 0.17)
	bank_material.roughness = 0.96
	_add_mainland_waterway(river_banks, bank_material, "Mainland_River_Banks", 0.10)
	var river := _add_mainland_waterway(river_points, river_material)
	if river != null:
		river.set_meta("waterway_type", "river")
	for index in range(5):
		var wetland := MeshInstance3D.new()
		wetland.name = "Mainland_Wetland_Pool_%02d" % index
		var pool := SphereMesh.new()
		pool.radius = 1.0
		pool.height = 0.16
		pool.radial_segments = 20
		pool.rings = 8
		wetland.mesh = pool
		wetland.scale = Vector3(18.0 + float(index % 2) * 8.0, 1.0, 12.0 + float(index % 3) * 5.0)
		var x := (-180.0 + float(index) * 20.0) * MAINLAND_SCALE
		var z := (230.0 + float(index % 2) * 30.0) * MAINLAND_SCALE
		wetland.position = Vector3(x, _mainland_height(x, z) + 0.28, z)
		wetland.material_override = river_material
		add_child(wetland)



func _build_coastal_rock_outcrops(coastline: PackedVector2Array, coastline_centre: Vector2) -> void:
	# A single MultiMesh keeps shoreline rock detail to one draw call on mobile.
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 1.0
	rock_mesh.height = 1.45
	rock_mesh.radial_segments = 8
	rock_mesh.rings = 4
	var rock_material := StandardMaterial3D.new()
	rock_material.albedo_color = Color(0.31, 0.32, 0.29)
	rock_material.roughness = 0.94
	rock_material.metallic = 0.02
	var rock_multimesh := MultiMesh.new()
	rock_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	rock_multimesh.mesh = rock_mesh
	var rock_count := maxi(24, int(coastline.size() / 3))
	rock_multimesh.instance_count = rock_count
	for rock_index in range(rock_count):
		var sample_index := int(float(rock_index) * float(coastline.size()) / float(rock_count))
		var coast_point: Vector2 = coastline[sample_index]
		var inward := (coastline_centre - coast_point).normalized()
		var tangent := Vector2(-inward.y, inward.x)
		var side_jitter := float((rock_index * 17) % 11) - 5.0
		var rock_position_2d := coast_point + inward * (8.0 + float(rock_index % 4) * 2.0) + tangent * side_jitter
		var rock_height := _mainland_height(rock_position_2d.x, rock_position_2d.y)
		var rock_width := 0.72 + float((rock_index * 7) % 5) * 0.20
		var rock_scale := Vector3(rock_width, 0.52 + float(rock_index % 3) * 0.16, rock_width * (0.82 + float(rock_index % 2) * 0.18))
		var rock_basis := Basis(Vector3.UP, float(rock_index) * 1.37).scaled(rock_scale)
		rock_multimesh.set_instance_transform(rock_index, Transform3D(rock_basis, Vector3(rock_position_2d.x, rock_height + 0.22, rock_position_2d.y)))
	var rock_instance := MultiMeshInstance3D.new()
	rock_instance.name = "Coastal_Rock_Outcrops"
	rock_instance.multimesh = rock_multimesh
	rock_instance.material_override = rock_material
	rock_instance.set_meta("shoreline_rock_count", rock_count)
	add_child(rock_instance)


func _build_natural_world_base() -> void:
	# One continuous, irregular landmass replaces the prototype's visible square edge.
	# A sea plane sits below the sand and terrain overlays. A polygon collision floor
	# follows the irregular coast so vehicles cannot drive across the visible ocean.
	var sea_plane := PlaneMesh.new()
	sea_plane.size = Vector2(3000.0, 3000.0)
	sea_plane.subdivide_width = 64
	sea_plane.subdivide_depth = 64
	var sea_shader := load("res://Assets/Materials/open_sea.gdshader") as Shader
	var sea_material := ShaderMaterial.new()
	sea_material.shader = sea_shader
	var sea_surface := MeshInstance3D.new()
	sea_surface.name = "Open_Water_Sea_Surface"
	sea_surface.mesh = sea_plane
	sea_surface.material_override = sea_material
	sea_surface.position = Vector3(0.0, -0.025, 0.0)
	sea_surface.set_meta("sea_extent", 3000.0)
	add_child(sea_surface)

	var coastline := PackedVector2Array([
		Vector2(-520.0, -650.0), Vector2(-390.0, -690.0), Vector2(-240.0, -660.0),
		Vector2(-80.0, -675.0), Vector2(90.0, -650.0), Vector2(245.0, -620.0),
		Vector2(390.0, -560.0), Vector2(470.0, -455.0), Vector2(450.0, -330.0),
		Vector2(500.0, -200.0), Vector2(475.0, -65.0), Vector2(510.0, 80.0),
		Vector2(455.0, 210.0), Vector2(430.0, 350.0), Vector2(360.0, 455.0),
		Vector2(220.0, 510.0), Vector2(70.0, 485.0), Vector2(-65.0, 520.0),
		Vector2(-210.0, 485.0), Vector2(-355.0, 510.0), Vector2(-470.0, 425.0),
		Vector2(-520.0, 300.0), Vector2(-495.0, 155.0), Vector2(-535.0, 20.0),
		Vector2(-500.0, -120.0), Vector2(-535.0, -270.0), Vector2(-490.0, -430.0)
	])
	for point_index in range(coastline.size()):
		coastline[point_index] *= MAINLAND_SCALE
	var anchor_centre := Vector2.ZERO
	for point in coastline:
		anchor_centre += point
	anchor_centre /= float(coastline.size())
	# Insert deterministic, low-amplitude headlands and coves between the major coast anchors.
	var refined_coastline := PackedVector2Array()
	for point_index in range(coastline.size()):
		var edge_start: Vector2 = coastline[point_index]
		var edge_end: Vector2 = coastline[(point_index + 1) % coastline.size()]
		refined_coastline.append(edge_start)
		for sample_index in range(3):
			var edge_t := float(sample_index + 1) / 4.0
			var sample_point := edge_start.lerp(edge_end, edge_t)
			var radial_direction := (sample_point - anchor_centre).normalized()
			var shoreline_wave := sin(float(point_index) * 1.71 + edge_t * TAU * 1.25) * 12.0 + cos(float(point_index) * 0.57 + edge_t * TAU * 2.1) * 5.0
			refined_coastline.append(sample_point + radial_direction * shoreline_wave)
	coastline = refined_coastline
	var coastline_centre := Vector2.ZERO
	for point in coastline:
		coastline_centre += point
	coastline_centre /= float(coastline.size())
	sea_surface.set_meta("coastline_sample_count", coastline.size())
	_build_coastal_rock_outcrops(coastline, coastline_centre)
	var inner_land := PackedVector2Array()
	for point in coastline:
		inner_land.append(coastline_centre + (point - coastline_centre) * 0.965)

	var sand_shader := load("res://Assets/Materials/coastal_sand.gdshader") as Shader
	var sand_material := ShaderMaterial.new()
	sand_material.shader = sand_shader
	_add_world_polygon_surface("Coastline_Sand_Band", coastline, -0.008, sand_material)

	var terrain_shader := load("res://Assets/Materials/world_terrain.gdshader") as Shader
	var terrain_material := ShaderMaterial.new()
	terrain_material.shader = terrain_shader
	_add_world_polygon_surface("World_Landmass_Surface", inner_land, 0.018, terrain_material)
	_add_world_landmass_collision(coastline)
	_build_mainland_heightfield(coastline)
	_build_mainland_forest_belts(coastline)
	_build_mainland_grassland_detail(coastline)
	_build_mainland_shrub_detail(coastline)
	_build_mainland_rural_roads_and_settlements(coastline)
	_build_mainland_river_bridge()
	_build_mainland_river_and_wetlands()
	_build_mainland_wetland_reeds(coastline)

	# Reserved northbound gateway: a stable future-region connection point.
	# It ends at the current coastline and does not instantiate another region.
	var expansion_gateway := Node3D.new()
	expansion_gateway.name = "World_Expansion_Gateway"
	expansion_gateway.position = Vector3(0.0, 0.0, -610.0 * MAINLAND_SCALE)
	expansion_gateway.set_meta("reserved_region_slot", "NORTH_EXPANSION_01")
	add_child(expansion_gateway)
	_city_road_surface(expansion_gateway, Vector3(12.0, 0.08, 72.0), Vector3(0.0, 0.05, -24.0))
	_city_box(expansion_gateway, Vector3(0.35, 4.0, 0.35), Vector3(-8.0, 2.0, -4.0), Color(0.22, 0.27, 0.28))
	_city_box(expansion_gateway, Vector3(0.35, 4.0, 0.35), Vector3(8.0, 2.0, -4.0), Color(0.22, 0.27, 0.28))
	_city_box(expansion_gateway, Vector3(17.0, 1.4, 0.35), Vector3(0.0, 3.5, -4.0), Color(0.12, 0.28, 0.25))
	_add_district_sign(expansion_gateway, "FUTURE REGION LINK", Vector3(0.0, 4.0, -4.25), Color(0.94, 0.86, 0.56))


func _build_city() -> void:
	# First open-world district: a 260 m x 260 m connected street grid.
	# Buildings use simple shared gameplay geometry for the mobile prototype;
	# detailed interiors, NPC routines and streamed districts come in later phases.
	_build_natural_world_base()

	var road_coordinates: Array[float] = [-96.0, -48.0, 0.0, 48.0, 96.0]
	var crosswalk_wide_road_transforms: Array[Transform3D] = []
	var crosswalk_standard_road_transforms: Array[Transform3D] = []
	var crosswalk_wide_cross_transforms: Array[Transform3D] = []
	var crosswalk_standard_cross_transforms: Array[Transform3D] = []
	var stopline_wide_road_transforms: Array[Transform3D] = []
	var stopline_standard_road_transforms: Array[Transform3D] = []
	var stopline_wide_cross_transforms: Array[Transform3D] = []
	var stopline_standard_cross_transforms: Array[Transform3D] = []
	for road_coordinate in road_coordinates:
		var road_width := 16.0 if is_zero_approx(road_coordinate) else 11.0
		_city_road_surface(self, Vector3(road_width, 0.08, 260.0), Vector3(road_coordinate, 0.0, 0.0))
		_city_road_surface(self, Vector3(260.0, 0.08, road_width), Vector3(0.0, 0.01, road_coordinate))

		# Sidewalks and pale curb edges run along both sides of every road.
		var sidewalk_offset := road_width * 0.5 + 1.5
		for side in [-1.0, 1.0]:
			_city_solid_box(self, Vector3(2.4, 0.16, 260.0), Vector3(road_coordinate + side * sidewalk_offset, 0.04, 0.0), Color(0.48, 0.50, 0.51))
			_city_solid_box(self, Vector3(260.0, 0.16, 2.4), Vector3(0.0, 0.04, road_coordinate + side * sidewalk_offset), Color(0.48, 0.50, 0.51))
			_city_box(self, Vector3(0.14, 0.10, 260.0), Vector3(road_coordinate + side * (road_width * 0.5 + 0.12), 0.10, 0.0), Color(0.78, 0.78, 0.72))
			_city_box(self, Vector3(260.0, 0.10, 0.14), Vector3(0.0, 0.10, road_coordinate + side * (road_width * 0.5 + 0.12)), Color(0.78, 0.78, 0.72))

	# Broken centre markings make the roads readable without filling the scene with detail.
	for road_coordinate in road_coordinates:
		for segment in range(-118, 119, 14):
			if abs(segment) % 48 < 9:
				continue
			_city_box(self, Vector3(0.16, 0.025, 4.2), Vector3(road_coordinate, 0.058, float(segment)), Color(0.92, 0.82, 0.38))
			_city_box(self, Vector3(4.2, 0.025, 0.16), Vector3(float(segment), 0.058, road_coordinate), Color(0.92, 0.82, 0.38))

	# Zebra crossings at the street-grid junctions improve road readability and pedestrian safety cues.
	for intersection_x in road_coordinates:
		for intersection_z in road_coordinates:
			var road_width_x := 16.0 if is_zero_approx(intersection_x) else 11.0
			var road_width_z := 16.0 if is_zero_approx(intersection_z) else 11.0
			for approach_side in [-1.0, 1.0]:
				var crossing_z: float = intersection_z + approach_side * (road_width_z * 0.5 + 1.0)
				for stripe_index in range(6):
					var stripe_z: float = crossing_z + (float(stripe_index) - 2.5) * 1.05
					var stripe_transform := Transform3D(Basis.IDENTITY, Vector3(intersection_x, 0.062, stripe_z))
					if is_zero_approx(intersection_x):
						crosswalk_wide_road_transforms.append(stripe_transform)
					else:
						crosswalk_standard_road_transforms.append(stripe_transform)
				var crossing_x: float = intersection_x + approach_side * (road_width_x * 0.5 + 1.0)
				for stripe_index in range(6):
					var stripe_x: float = crossing_x + (float(stripe_index) - 2.5) * 1.05
					var stripe_transform := Transform3D(Basis.IDENTITY, Vector3(stripe_x, 0.062, intersection_z))
					if is_zero_approx(intersection_z):
						crosswalk_wide_cross_transforms.append(stripe_transform)
					else:
						crosswalk_standard_cross_transforms.append(stripe_transform)
				var stopline_z: float = crossing_z - approach_side * 3.8
				var stopline_road_transform := Transform3D(Basis.IDENTITY, Vector3(intersection_x, 0.063, stopline_z))
				if is_zero_approx(intersection_x):
					stopline_wide_road_transforms.append(stopline_road_transform)
				else:
					stopline_standard_road_transforms.append(stopline_road_transform)
				var stopline_x: float = crossing_x - approach_side * 3.8
				var stopline_cross_transform := Transform3D(Basis.IDENTITY, Vector3(stopline_x, 0.063, intersection_z))
				if is_zero_approx(intersection_z):
					stopline_wide_cross_transforms.append(stopline_cross_transform)
				else:
					stopline_standard_cross_transforms.append(stopline_cross_transform)
	var crosswalk_material := _city_material(Color(0.88, 0.88, 0.82))
	_add_city_detail_multimesh(self, Vector3(14.8, 0.035, 0.62), crosswalk_material, crosswalk_wide_road_transforms)
	_add_city_detail_multimesh(self, Vector3(9.8, 0.035, 0.62), crosswalk_material, crosswalk_standard_road_transforms)
	_add_city_detail_multimesh(self, Vector3(0.62, 0.035, 14.8), crosswalk_material, crosswalk_wide_cross_transforms)
	_add_city_detail_multimesh(self, Vector3(0.62, 0.035, 9.8), crosswalk_material, crosswalk_standard_cross_transforms)
	_add_city_detail_multimesh(self, Vector3(14.8, 0.035, 0.18), crosswalk_material, stopline_wide_road_transforms)
	_add_city_detail_multimesh(self, Vector3(9.8, 0.035, 0.18), crosswalk_material, stopline_standard_road_transforms)
	_add_city_detail_multimesh(self, Vector3(0.18, 0.035, 14.8), crosswalk_material, stopline_wide_cross_transforms)
	_add_city_detail_multimesh(self, Vector3(0.18, 0.035, 9.8), crosswalk_material, stopline_standard_cross_transforms)

	# Clearly marked enterable shop near the player's starting area.
	_build_city_building(Vector3(-15.0, 0.0, 15.0), 13.0, 13.0, 18.0, Color(0.18, 0.38, 0.43), true)

	# Populate the blocks around the central starting intersection.
	# The centre stays open so the player, starter car and first checkpoints remain clear.
	var block_centres: Array[float] = [-72.0, -24.0, 24.0, 72.0]
	var facade_palette: Array[Color] = [
		Color(0.55, 0.57, 0.59),
		Color(0.68, 0.58, 0.46),
		Color(0.43, 0.51, 0.59),
		Color(0.70, 0.68, 0.61),
		Color(0.49, 0.55, 0.48),
		Color(0.62, 0.49, 0.43)
	]
	for block_x in block_centres:
		for block_z in block_centres:
			if absf(block_x) < 30.0 and absf(block_z) < 30.0:
				continue
			var block_seed: int = abs(int(block_x * 3.0 + block_z * 5.0 + (block_x * block_z) / 25.0))
			var first_height := 12.0 + float((block_seed * 7) % 19)
			var second_height := 10.0 + float((block_seed * 11 + 5) % 17)
			var first_color: Color = facade_palette[block_seed % facade_palette.size()]
			var second_color: Color = facade_palette[(block_seed + 3) % facade_palette.size()]
			_build_city_building(Vector3(block_x - 7.0, 0.0, block_z - 7.0), 13.0, 13.0, first_height, first_color, block_seed % 3 == 0)
			_build_city_building(Vector3(block_x + 7.0, 0.0, block_z + 7.0), 13.0, 13.0, second_height, second_color, block_seed % 4 == 0)

	# Street trees soften the concrete grid and add recognizable Dhaka avenue silhouettes.
	for avenue in [-96.0, -48.0, 48.0, 96.0]:
		for tree_z in range(-108, 109, 36):
			if absf(float(tree_z) - avenue) < 12.0:
				continue
			_build_city_tree(self, Vector3(avenue + 10.5, 0.0, float(tree_z)), 0.82 + float(abs(tree_z) % 3) * 0.12)
			_build_city_tree(self, Vector3(float(tree_z), 0.0, avenue - 10.5), 0.88 + float(abs(int(avenue)) % 2) * 0.1)

	# Simple street furniture on the main avenues; these are visual landmarks for navigation.
	for street_position in [-96.0, -48.0, 48.0, 96.0]:
		_build_city_streetlight(Vector3(-10.5, 0.0, street_position))
		_build_city_streetlight(Vector3(10.5, 0.0, street_position))
		_build_city_streetlight(Vector3(street_position, 0.0, -10.5))
		_build_city_streetlight(Vector3(street_position, 0.0, 10.5))

	_build_city_service_stations()
	_build_city_bus_stops()
	_build_city_buses()
	_build_city_traffic_lights()
	_build_city_speed_cameras()
	_build_outer_districts()
	_build_city_major_landmarks()
	_build_city_properties()
	_build_city_property_interiors()
	_build_city_institutions()
	_build_city_bank()
	_build_city_races()
	_build_city_collectibles()
	_build_city_businesses()
	_build_city_facilities()
	city_sun = DirectionalLight3D.new()
	city_sun.name = "DhakaSunAndMoon"
	city_sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	city_sun.light_energy = 1.2
	city_sun.shadow_enabled = true
	add_child(city_sun)
	var environment_node := WorldEnvironment.new()
	city_environment = Environment.new()
	city_environment.background_mode = Environment.BG_SKY
	city_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	city_environment.ambient_light_color = Color(0.55, 0.62, 0.72)
	city_environment.ambient_light_energy = 0.8
	city_environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	city_environment.ambient_light_sky_contribution = 0.35
	environment_node.environment = city_environment
	add_child(environment_node)
	_update_day_night_visuals()




func _build_city_bus_stops() -> void:
	# Four compact roadside shelters placed on clear outer sidewalks.
	var stop_positions: Array[Vector3] = [
		Vector3(-89.5, 0.0, 0.0),
		Vector3(89.5, 0.0, 0.0),
		Vector3(0.0, 0.0, -89.5),
		Vector3(0.0, 0.0, 89.5),
		Vector3(0.0, 0.0, -455.0),
		Vector3(0.0, 0.0, -520.0)
	]
	for index in range(stop_positions.size()):
		var stop := Node3D.new()
		stop.name = "University_Bus_Stop_%02d" % (index - 3) if index >= 4 else "City_Bus_Stop_%02d" % (index + 1)
		stop.position = stop_positions[index]
		if index >= 2:
			stop.rotation.y = PI * 0.5
		add_child(stop)
		# Roof canopy and rear weather panel.
		_city_box(stop, Vector3(3.6, 0.16, 1.85), Vector3(0.0, 2.55, 0.0), Color(0.12, 0.24, 0.29))
		_city_box(stop, Vector3(3.35, 1.45, 0.10), Vector3(0.0, 1.35, 0.78), Color(0.34, 0.43, 0.45))
		# Slim steel supports and a simple public bench.
		var shelter_post_index := 0
		for post_x in [-1.62, 1.62]:
			for post_z in [-0.76, 0.76]:
				var post_position := Vector3(post_x, 1.25, post_z)
				_city_box(stop, Vector3(0.10, 2.45, 0.10), post_position, Color(0.55, 0.59, 0.60))
				_city_collision_box(stop, "Shelter_Post_Collision_%02d" % shelter_post_index, Vector3(0.10, 2.45, 0.10), post_position)
				shelter_post_index += 1
		_city_box(stop, Vector3(2.45, 0.14, 0.48), Vector3(0.0, 0.62, -0.18), Color(0.23, 0.27, 0.29))
		_city_collision_box(stop, "Shelter_Bench_Collision", Vector3(2.45, 0.14, 0.48), Vector3(0.0, 0.62, -0.18))
		for bench_leg_x in [-1.05, 1.05]:
			_city_box(stop, Vector3(0.10, 0.58, 0.10), Vector3(bench_leg_x, 0.31, -0.18), Color(0.42, 0.46, 0.47))
		# A readable sign helps identify the stop from the street.
		_city_box(stop, Vector3(1.35, 0.62, 0.12), Vector3(-1.0, 2.05, -0.84), Color(0.04, 0.20, 0.25))
		var stop_label := Label3D.new()
		stop_label.text = "BUS STOP"
		stop_label.font_size = 26
		stop_label.pixel_size = 0.008
		stop_label.position = Vector3(-1.0, 2.08, -0.92)
		stop_label.modulate = Color(0.72, 0.94, 0.94)
		stop.add_child(stop_label)
		# Replace the procedural shelter shell with a batched authored transit-stop GLB; retain collision proxies and route text.
		var authored_stop := _instantiate_world_asset("Dhaka_Bus_Stop", stop)
		if authored_stop != null:
			for old_stop_visual in stop.get_children():
				if old_stop_visual is MeshInstance3D:
					old_stop_visual.visible = false
		# Add a compact civic detail cluster at every transit hub: litter bin, reflective bollards and planted edge.
		var street_furniture := _instantiate_world_asset("Dhaka_Street_Furniture_Kit", stop, Vector3(2.55, 0.0, 1.45), Vector3.ONE * 0.62)
		if street_furniture != null:
			street_furniture.name = "Transit_Street_Furniture_Kit"
		# A small Dhaka-style street kiosk gives selected transit stops a real landmark.
		if index == 0 or index == 4:
			_instantiate_world_asset("Dhaka_Street_Kiosk", stop, Vector3(2.75, 0.0, -0.25), Vector3.ONE * 0.62)



func _build_city_traffic_lights() -> void:
	var pole_color := Color(0.18, 0.21, 0.23)
	var housing_color := Color(0.035, 0.045, 0.052)
	var red_material := _city_material(Color(0.82, 0.025, 0.018))
	var yellow_material := _city_material(Color(0.98, 0.52, 0.035))
	var green_material := _city_material(Color(0.025, 0.78, 0.20))
	red_material.emission_enabled = true
	red_material.emission = Color(0.9, 0.015, 0.008)
	red_material.emission_energy_multiplier = 1.35
	yellow_material.emission_enabled = true
	yellow_material.emission = Color(1.0, 0.42, 0.015)
	yellow_material.emission_energy_multiplier = 1.25
	green_material.emission_enabled = true
	green_material.emission = Color(0.015, 0.9, 0.12)
	green_material.emission_energy_multiplier = 1.25
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.14
	lamp_mesh.height = 0.28
	var signal_positions: Array[Vector3] = [Vector3(-8.7, 0.0, -3.8), Vector3(8.7, 0.0, 3.8)]
	for signal_index in range(signal_positions.size()):
		var traffic_signal := Node3D.new()
		traffic_signal.name = "Traffic_Signal_Positive" if signal_index == 0 else "Traffic_Signal_Negative"
		traffic_signal.position = signal_positions[signal_index]
		traffic_signal.rotation.y = PI if signal_index == 1 else 0.0
		add_child(traffic_signal)
		var authored_signal := _instantiate_world_asset("Dhaka_Traffic_Signal", traffic_signal)
		if authored_signal == null:
			_city_box(traffic_signal, Vector3(0.16, 4.6, 0.16), Vector3(0.0, 2.3, 0.0), pole_color)
			_city_box(traffic_signal, Vector3(0.62, 1.62, 0.38), Vector3(0.0, 4.65, -0.02), housing_color)
		var red_lamp := MeshInstance3D.new()
		red_lamp.mesh = lamp_mesh
		red_lamp.position = Vector3(0.0, 5.15, -0.235)
		red_lamp.material_override = red_material
		traffic_signal.add_child(red_lamp)
		var yellow_lamp := MeshInstance3D.new()
		yellow_lamp.mesh = lamp_mesh
		yellow_lamp.position = Vector3(0.0, 4.68, -0.235)
		yellow_lamp.material_override = yellow_material
		traffic_signal.add_child(yellow_lamp)
		var green_lamp := MeshInstance3D.new()
		green_lamp.mesh = lamp_mesh
		green_lamp.position = Vector3(0.0, 4.21, -0.235)
		green_lamp.material_override = green_material
		traffic_signal.add_child(green_lamp)
		if signal_index == 0:
			traffic_positive_red_lamps.append(red_lamp)
			traffic_positive_yellow_lamps.append(yellow_lamp)
			traffic_positive_green_lamps.append(green_lamp)
		else:
			traffic_negative_red_lamps.append(red_lamp)
			traffic_negative_yellow_lamps.append(yellow_lamp)
			traffic_negative_green_lamps.append(green_lamp)
	_build_pedestrian_crossing_signals()
	_refresh_traffic_light_visuals()


func _build_city_speed_cameras() -> void:
	var pole_material := _city_material(Color(0.18, 0.22, 0.25))
	var camera_material := _city_material(Color(0.055, 0.075, 0.09))
	var lens_material := _city_material(Color(0.82, 0.12, 0.06))
	lens_material.emission_enabled = true
	lens_material.emission = Color(1.0, 0.04, 0.015)
	lens_material.emission_energy_multiplier = 0.65
	for index in range(speed_camera_positions.size()):
		var camera_root := Node3D.new()
		camera_root.name = "Speed_Camera_%02d" % (index + 1)
		camera_root.position = speed_camera_positions[index]
		add_child(camera_root)
		var authored_camera := _instantiate_world_asset("Dhaka_Speed_Camera", camera_root)
		if authored_camera == null:
			_city_box(camera_root, Vector3(0.14, 3.8, 0.14), Vector3(0.0, 1.9, 0.0), pole_material.albedo_color)
			_city_box(camera_root, Vector3(0.82, 0.46, 0.58), Vector3(0.0, 3.92, -0.08), camera_material.albedo_color).material_override = camera_material
			_city_box(camera_root, Vector3(0.22, 0.16, 0.06), Vector3(0.0, 3.92, -0.39), lens_material.albedo_color).material_override = lens_material
		var sign_label := Label3D.new()
		sign_label.text = "SPEED 50"
		sign_label.font_size = 28
		sign_label.position = Vector3(0.0, 2.75, -0.42)
		sign_label.modulate = Color(1.0, 0.88, 0.36)
		sign_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		camera_root.add_child(sign_label)
		var flash := OmniLight3D.new()
		flash.name = "Speed_Camera_Flash"
		flash.position = Vector3(0.0, 3.92, -0.5)
		flash.light_color = Color(1.0, 0.08, 0.025)
		flash.light_energy = 2.0
		flash.omni_range = 7.0
		flash.visible = false
		camera_root.add_child(flash)
		speed_camera_flash_lights.append(flash)


func _build_pedestrian_crossing_signals() -> void:
	var pole_material := _city_material(Color(0.16, 0.19, 0.21))
	var housing_material := _city_material(Color(0.025, 0.032, 0.038))
	var wait_material := _city_material(Color(0.78, 0.035, 0.025))
	var walk_material := _city_material(Color(0.035, 0.82, 0.24))
	wait_material.emission_enabled = true
	wait_material.emission = Color(1.0, 0.015, 0.008)
	wait_material.emission_energy_multiplier = 1.2
	walk_material.emission_enabled = true
	walk_material.emission = Color(0.02, 1.0, 0.12)
	walk_material.emission_energy_multiplier = 1.3
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.105
	lamp_mesh.height = 0.21
	for corner_x in [-1.0, 1.0]:
		for corner_z in [-1.0, 1.0]:
			var signal_head := Node3D.new()
			signal_head.name = "Pedestrian_Crossing_Signal_%s_%s" % ["West" if corner_x < 0.0 else "East", "North" if corner_z < 0.0 else "South"]
			signal_head.position = Vector3(corner_x * 9.7, 0.0, corner_z * 9.7)
			add_child(signal_head)
			_city_box(signal_head, Vector3(0.12, 2.5, 0.12), Vector3(0.0, 1.25, 0.0), pole_material.albedo_color)
			_city_box(signal_head, Vector3(0.48, 0.78, 0.28), Vector3(0.0, 2.68, -0.02), housing_material.albedo_color)
			var wait_lamp := MeshInstance3D.new()
			wait_lamp.name = "Pedestrian_Wait_Lamp"
			wait_lamp.mesh = lamp_mesh
			wait_lamp.position = Vector3(0.0, 2.88, -0.19)
			wait_lamp.material_override = wait_material
			signal_head.add_child(wait_lamp)
			var walk_lamp := MeshInstance3D.new()
			walk_lamp.name = "Pedestrian_Walk_Lamp"
			walk_lamp.mesh = lamp_mesh
			walk_lamp.position = Vector3(0.0, 2.43, -0.19)
			walk_lamp.material_override = walk_material
			signal_head.add_child(walk_lamp)
			pedestrian_wait_lamps.append(wait_lamp)
			pedestrian_walk_lamps.append(walk_lamp)


func _refresh_traffic_light_visuals() -> void:
	var positive_red := traffic_light_phase >= 2
	var positive_yellow := traffic_light_phase == 1
	var positive_green := traffic_light_phase == 0
	var negative_red := traffic_light_phase <= 1 or traffic_light_phase == 4
	var negative_yellow := traffic_light_phase == 3
	var negative_green := traffic_light_phase == 2
	var pedestrian_walk := traffic_light_phase == 4
	for lamp in traffic_positive_red_lamps:
		lamp.visible = positive_red
	for lamp in traffic_positive_yellow_lamps:
		lamp.visible = positive_yellow
	for lamp in traffic_positive_green_lamps:
		lamp.visible = positive_green
	for lamp in traffic_negative_red_lamps:
		lamp.visible = negative_red
	for lamp in traffic_negative_yellow_lamps:
		lamp.visible = negative_yellow
	for lamp in traffic_negative_green_lamps:
		lamp.visible = negative_green
	for lamp in pedestrian_wait_lamps:
		lamp.visible = not pedestrian_walk
	for lamp in pedestrian_walk_lamps:
		lamp.visible = pedestrian_walk


func _update_traffic_lights(delta: float) -> void:
	traffic_light_timer += delta
	var phase_duration := 10.0 if traffic_light_phase == 0 or traffic_light_phase == 2 else (6.5 if traffic_light_phase == 4 else 2.0)
	if traffic_light_timer >= phase_duration:
		traffic_light_timer -= phase_duration
		traffic_light_phase = (traffic_light_phase + 1) % 5
		_refresh_traffic_light_visuals()


func _instantiate_world_asset(asset_name: String, parent: Node3D, local_position: Vector3 = Vector3.ZERO, asset_scale: Vector3 = Vector3.ONE) -> Node3D:
	var asset_path := "res://Assets/WorldKit/%s.glb" % asset_name
	if not ResourceLoader.exists(asset_path):
		return null
	var packed_asset := load(asset_path) as PackedScene
	if packed_asset == null:
		push_warning("World asset could not be loaded: " + asset_path)
		return null
	var instance := packed_asset.instantiate() as Node3D
	if instance == null:
		push_warning("World asset root is not Node3D: " + asset_path)
		return null
	instance.name = asset_name
	instance.position = local_position
	instance.scale = asset_scale
	instance.set_meta("production_world_asset", asset_name)
	# Apply distance visibility to imported GLB meshes so detailed props do not consume
	# full mobile rendering cost across the entire open-world view.
	var landmark_assets: Array[String] = [
		"Dhaka_Office_Tower", "Dhaka_Apartment_Block", "Dhaka_Suburban_Townhouse",
		"Dhaka_Industrial_Warehouse", "Dhaka_Commercial_Airliner", "Dhaka_River_Cargo_Launch",
		"Dhaka_Fuel_Station", "Dhaka_Neighbourhood_Mosque", "Dhaka_Rural_School",
		"Dhaka_Community_Clinic", "Dhaka_Rural_Community_Hall", "Dhaka_Rural_Police_Post"
	]
	var visibility_end: float = [420.0, 650.0, 900.0][graphics_quality] if landmark_assets.has(asset_name) else [105.0, 155.0, 225.0][graphics_quality]
	for mesh_node in instance.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		mesh_instance.visibility_range_end = visibility_end
		mesh_instance.visibility_range_end_margin = minf(24.0, visibility_end * 0.08)
		if graphics_quality == 0:
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _build_city_tree(parent: Node3D, world_position: Vector3, tree_scale: float = 1.0) -> void:
	# Prefer the authored tropical tree GLB; retain the procedural fallback for editor previews.
	var authored_tree := _instantiate_world_asset("Dhaka_Tropical_Tree", parent, world_position, Vector3.ONE * tree_scale)
	if authored_tree != null:
		return
	# Shared low-poly meshes: two draw calls per tree, no per-tree physics bodies.
	if city_tree_trunk_mesh == null:
		city_tree_trunk_mesh = CylinderMesh.new()
		city_tree_trunk_mesh.top_radius = 0.16
		city_tree_trunk_mesh.bottom_radius = 0.28
		city_tree_trunk_mesh.height = 3.2
		city_tree_canopy_mesh = SphereMesh.new()
		city_tree_canopy_mesh.radius = 1.55
		city_tree_canopy_mesh.height = 3.0
	var trunk := MeshInstance3D.new()
	trunk.mesh = city_tree_trunk_mesh
	trunk.position = world_position + Vector3(0.0, 1.6 * tree_scale, 0.0)
	trunk.scale = Vector3.ONE * tree_scale
	trunk.material_override = _city_material(Color(0.28, 0.19, 0.12))
	parent.add_child(trunk)
	var canopy := MeshInstance3D.new()
	canopy.mesh = city_tree_canopy_mesh
	canopy.position = world_position + Vector3(0.0, 4.0 * tree_scale, 0.0)
	canopy.scale = Vector3(1.0, 0.92, 1.0) * tree_scale
	canopy.material_override = _city_material(Color(0.13, 0.34, 0.19))
	parent.add_child(canopy)


func _add_district_sign(parent: Node3D, text_value: String, position: Vector3, color: Color = Color(0.35, 0.92, 1.0)) -> void:
	var sign := Label3D.new()
	sign.text = text_value
	sign.position = position
	sign.font_size = 34
	sign.pixel_size = 0.012
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate = color
	parent.add_child(sign)



func _build_metro_core_civic_plaza() -> void:
	# A recognizable Metro Core skyline benchmark between the starter grid and northern arterial.
	var plaza := Node3D.new()
	plaza.name = "Metro_Core_Civic_Plaza"
	plaza.position = Vector3(-60.0, 0.0, -145.0)
	add_child(plaza)
	_city_solid_box(plaza, Vector3(92.0, 0.22, 58.0), Vector3(0.0, 0.0, 0.0), Color(0.34, 0.37, 0.38))
	_city_box(plaza, Vector3(68.0, 0.12, 24.0), Vector3(0.0, 0.18, 0.0), Color(0.22, 0.26, 0.29))
	# Low civic podium links both towers and creates a clear landmark silhouette.
	_city_solid_box(plaza, Vector3(58.0, 8.0, 22.0), Vector3(0.0, 4.0, 0.0), Color(0.43, 0.49, 0.52))
	_city_box(plaza, Vector3(60.0, 0.55, 24.0), Vector3(0.0, 8.15, 0.0), Color(0.12, 0.22, 0.28))
	if city_window_material == null:
		city_window_material = StandardMaterial3D.new()
		city_window_material.albedo_color = Color(0.10, 0.22, 0.31)
		city_window_material.metallic = 0.25
		city_window_material.roughness = 0.2
		city_window_material.emission_enabled = true
		city_window_material.emission = Color(1.0, 0.68, 0.32)
		city_window_material.emission_energy_multiplier = 0.0
		city_window_materials.append(city_window_material)
	for tower_index in range(2):
		var tower_x := -22.0 if tower_index == 0 else 22.0
		var tower_height := 48.0 if tower_index == 0 else 62.0
		var tower := StaticBody3D.new()
		tower.name = "Civic_Tower_West" if tower_index == 0 else "Civic_Tower_East"
		tower.position = Vector3(tower_x, 0.0, -1.0)
		plaza.add_child(tower)
		var tower_collision := CollisionShape3D.new()
		var tower_shape := BoxShape3D.new()
		tower_shape.size = Vector3(17.0, tower_height, 17.0)
		tower_collision.position.y = tower_height * 0.5
		tower_collision.shape = tower_shape
		tower.add_child(tower_collision)
		_city_box(tower, Vector3(17.0, tower_height, 17.0), Vector3(0.0, tower_height * 0.5, 0.0), Color(0.24, 0.34, 0.41))
		_city_box(tower, Vector3(17.8, 0.65, 17.8), Vector3(0.0, tower_height + 0.32, 0.0), Color(0.16, 0.21, 0.25))
		var window_transforms: Array[Transform3D] = []
		var side_window_transforms: Array[Transform3D] = []
		var mullion_transforms: Array[Transform3D] = []
		var side_mullion_transforms: Array[Transform3D] = []
		var floor_band_transforms: Array[Transform3D] = []
		var floor_count := int(floor((tower_height - 5.0) / 4.0))
		for floor_index in range(floor_count):
			var window_y := 3.4 + float(floor_index) * 4.0
			for window_index in range(4):
				var window_x := -6.0 + float(window_index) * 4.0
				var window_z := -6.0 + float(window_index) * 4.0
				window_transforms.append(Transform3D(Basis.IDENTITY, Vector3(window_x, window_y, -8.62)))
				window_transforms.append(Transform3D(Basis.IDENTITY, Vector3(window_x, window_y, 8.62)))
				side_window_transforms.append(Transform3D(Basis.IDENTITY, Vector3(-8.62, window_y, window_z)))
				side_window_transforms.append(Transform3D(Basis.IDENTITY, Vector3(8.62, window_y, window_z)))
			mullion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, window_y + 1.9, -8.72)))
			mullion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, window_y + 1.9, 8.72)))
			side_mullion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(-8.72, window_y + 1.9, 0.0)))
			side_mullion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(8.72, window_y + 1.9, 0.0)))
			floor_band_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, window_y + 2.0, -8.72)))
			floor_band_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, window_y + 2.0, 8.72)))
		var tower_frame_material := _city_material(Color(0.68, 0.74, 0.77))
		_add_city_detail_multimesh(tower, Vector3(3.15, 2.55, 0.10), city_window_material, window_transforms)
		_add_city_detail_multimesh(tower, Vector3(0.10, 2.55, 3.15), city_window_material, side_window_transforms)
		_add_city_detail_multimesh(tower, Vector3(0.16, 3.8, 0.12), tower_frame_material, mullion_transforms)
		_add_city_detail_multimesh(tower, Vector3(0.12, 3.8, 0.16), tower_frame_material, side_mullion_transforms)
		_add_city_detail_multimesh(tower, Vector3(17.3, 0.12, 0.12), tower_frame_material, floor_band_transforms)
		# A compact rooftop service core and beacon break up the otherwise flat roof silhouette.
		_city_box(tower, Vector3(5.2, 2.4, 5.2), Vector3(0.0, tower_height + 1.5, 0.0), Color(0.19, 0.24, 0.28))
		var beacon_material := _city_material(Color(0.72, 0.12, 0.08))
		beacon_material.emission_enabled = true
		beacon_material.emission = Color(1.0, 0.12, 0.06)
		beacon_material.emission_energy_multiplier = 0.8
		_city_box(tower, Vector3(0.55, 0.55, 0.55), Vector3(0.0, tower_height + 2.95, 0.0), beacon_material.albedo_color).material_override = beacon_material
	# Landscaped edges, benches and a lit civic sign make the plaza feel like a destination.
	for planter_x in [-38.0, 38.0]:
		_city_solid_box(plaza, Vector3(7.0, 0.8, 30.0), Vector3(planter_x, 0.4, 0.0), Color(0.27, 0.31, 0.28))
		for tree_z in [-10.0, 0.0, 10.0]:
			_build_city_tree(plaza, Vector3(planter_x, 0.8, tree_z), 4.0)
	for bench_z in [-18.0, 18.0]:
		_city_box(plaza, Vector3(8.0, 0.32, 1.1), Vector3(0.0, 0.62, bench_z), Color(0.36, 0.22, 0.13))
		_city_box(plaza, Vector3(8.0, 0.22, 0.22), Vector3(0.0, 1.05, bench_z + 0.38), Color(0.22, 0.25, 0.27))
	_add_district_sign(plaza, "METRO CORE  •  CIVIC PLAZA", Vector3(0.0, 12.0, 14.0), Color(0.36, 0.78, 0.92))


func _build_region_connector(connector_name: String, center: Vector3, length: float, width: float, north_south: bool) -> void:
	# Continuous, collidable arterial links join the four outer districts to Metro Core.
	var connector := Node3D.new()
	connector.name = connector_name
	connector.position = center
	add_child(connector)
	var road_size := Vector3(width, 0.08, length) if north_south else Vector3(length, 0.08, width)
	_city_road_surface(connector, road_size, Vector3.ZERO)
	var edge_offset := width * 0.5 - 0.16
	if north_south:
		for side in [-1.0, 1.0]:
			_city_box(connector, Vector3(0.14, 0.10, length), Vector3(side * edge_offset, 0.09, 0.0), Color(0.72, 0.73, 0.68))
		for segment in range(-int(length * 0.5) + 7, int(length * 0.5) - 3, 14):
			_city_box(connector, Vector3(0.16, 0.025, 4.2), Vector3(0.0, 0.058, float(segment)), Color(0.92, 0.82, 0.38))
	else:
		for side in [-1.0, 1.0]:
			_city_box(connector, Vector3(length, 0.10, 0.14), Vector3(0.0, 0.09, side * edge_offset), Color(0.72, 0.73, 0.68))
		for segment in range(-int(length * 0.5) + 7, int(length * 0.5) - 3, 14):
			_city_box(connector, Vector3(4.2, 0.025, 0.16), Vector3(float(segment), 0.058, 0.0), Color(0.92, 0.82, 0.38))


	# Oversized route boards stand beside the carriageway without narrowing the drivable lane.
	var destination_name := "AIRPORT" if connector_name.contains("Airport_Expressway") else "DEFENCE AREA" if connector_name.contains("Defence") else "RIVER PORT" if connector_name.contains("River_Port") else "INDUSTRIAL ESTATE" if connector_name.contains("Industrial") else "LAKESIDE PARK"
	var sign_position := Vector3(width * 0.5 + 3.8, 0.0, -length * 0.5 + 13.0) if north_south else Vector3(-length * 0.5 + 13.0, 0.0, width * 0.5 + 3.8)
	var wayfinding := Node3D.new()
	wayfinding.name = "Wayfinding_Sign"
	wayfinding.position = sign_position
	connector.add_child(wayfinding)
	_city_box(wayfinding, Vector3(0.32, 5.0, 0.32), Vector3(-1.8, 2.5, 0.0), Color(0.24, 0.27, 0.29))
	_city_box(wayfinding, Vector3(0.32, 5.0, 0.32), Vector3(1.8, 2.5, 0.0), Color(0.24, 0.27, 0.29))
	_city_box(wayfinding, Vector3(5.8, 1.8, 0.35), Vector3(0.0, 5.0, 0.0), Color(0.035, 0.22, 0.19))
	_city_box(wayfinding, Vector3(5.55, 0.08, 0.12), Vector3(0.0, 4.12, -0.20), Color(0.92, 0.78, 0.28))
	_add_district_sign(wayfinding, destination_name, Vector3(0.0, 5.25, -0.24), Color(0.94, 0.98, 0.88))

func _build_suburban_neighbourhood_belt() -> void:
	# Four small residential pockets bridge the dense Metro Core and the major outer districts.
	# Repeated authored townhouse scenes share imported mesh resources and use simple collision proxies.
	var neighbourhood_sites: Array[Vector2] = [
		Vector2(-185.0, -185.0), Vector2(185.0, -185.0),
		Vector2(-185.0, 185.0), Vector2(185.0, 185.0)
	]
	var house_offsets: Array[Vector3] = [
		Vector3(-17.0, 0.0, -14.0), Vector3(17.0, 0.0, -14.0), Vector3(0.0, 0.0, 22.0)
	]
	for site_index in range(neighbourhood_sites.size()):
		var centre: Vector2 = neighbourhood_sites[site_index]
		var centre_height := _mainland_height(centre.x, centre.y)
		var neighbourhood := Node3D.new()
		neighbourhood.name = "Metro_Suburban_Neighbourhood_%02d" % (site_index + 1)
		neighbourhood.position = Vector3(centre.x, centre_height, centre.y)
		neighbourhood.add_to_group("metro_suburban_neighbourhood")
		neighbourhood.set_meta("authored_home_count", house_offsets.size())
		add_child(neighbourhood)
		_city_solid_box(neighbourhood, Vector3(62.0, 0.16, 58.0), Vector3(0.0, -0.04, 0.0), Color(0.29, 0.34, 0.29))
		_city_road_surface(neighbourhood, Vector3(54.0, 0.08, 7.5), Vector3(0.0, 0.08, 0.0))
		_city_road_surface(neighbourhood, Vector3(7.5, 0.08, 14.0), Vector3(0.0, 0.08, 10.0))
		for side in [-1.0, 1.0]:
			_city_solid_box(neighbourhood, Vector3(54.0, 0.12, 1.8), Vector3(0.0, 0.08, side * 4.9), Color(0.52, 0.53, 0.49))
		for house_index in range(house_offsets.size()):
			var offset: Vector3 = house_offsets[house_index]
			var world_x := centre.x + offset.x
			var world_z := centre.y + offset.z
			var local_y := _mainland_height(world_x, world_z) - centre_height
			var home := _instantiate_world_asset("Dhaka_Suburban_Townhouse", neighbourhood, Vector3(offset.x, local_y, offset.z), Vector3(0.84, 0.84, 0.84))
			if is_instance_valid(home):
				home.rotation.y = PI if house_index < 2 else 0.0
				home.set_meta("suburban_home", true)
				var home_body := StaticBody3D.new()
				var home_collision := CollisionShape3D.new()
				var home_shape := BoxShape3D.new()
				home_shape.size = Vector3(11.0, 8.0, 13.0)
				home_collision.shape = home_shape
				home_collision.position.y = 4.0
				home_body.add_child(home_collision)
				home.add_child(home_body)
		for tree_index in range(4):
			var tree_angle := float(tree_index) * TAU / 4.0 + 0.35
			var tree_offset := Vector3(cos(tree_angle) * 27.0, 0.0, sin(tree_angle) * 24.0)
			var tree_world_x := centre.x + tree_offset.x
			var tree_world_z := centre.y + tree_offset.z
			_build_city_tree(neighbourhood, Vector3(tree_offset.x, _mainland_height(tree_world_x, tree_world_z) - centre_height, tree_offset.z), 0.78 + float(tree_index % 2) * 0.12)
		# Two warm street lamps per pocket also participate in the global day/night lighting cycle.
		for lamp_side in [-1.0, 1.0]:
			var lamp_x: float = centre.x + float(lamp_side) * 23.0
			var lamp_z: float = centre.y - 1.0
			_build_city_streetlight(Vector3(lamp_x, _mainland_height(lamp_x, lamp_z), lamp_z))
		neighbourhood.set_meta("built_home_count", house_offsets.size())


func _build_outer_districts() -> void:
	# Expand the playable map with recognizable destinations beyond the starter city.
	# Landmarks use shared procedural meshes and sparse collision to remain mobile-friendly.

	# EAST: international airport with runway, taxi lanes, terminal and a parked passenger jet.
	var airport := Node3D.new()
	airport.name = "East_Dhaka_International_Airport"
	airport.position = Vector3(300.0, 0.0, 0.0)
	add_child(airport)
	_city_solid_box(airport, Vector3(210.0, 0.12, 150.0), Vector3.ZERO, Color(0.30, 0.36, 0.31))
	_city_solid_box(airport, Vector3(170.0, 0.10, 24.0), Vector3(0.0, 0.12, -38.0), Color(0.12, 0.13, 0.14))
	for stripe_x in range(-78, 79, 18):
		_city_box(airport, Vector3(9.0, 0.025, 0.28), Vector3(float(stripe_x), 0.19, -38.0), Color(0.92, 0.91, 0.78))

	# Runway threshold piano-key markings and a connected taxiway/apron.
	for threshold_x in [-1.0, 1.0]:
		for stripe_index in range(6):
			var threshold_z := -38.0 + (float(stripe_index) - 2.5) * 2.6
			_city_box(airport, Vector3(0.24, 0.028, 1.7), Vector3(threshold_x * 78.0, 0.205, threshold_z), Color(0.94, 0.94, 0.88))
	var taxiway := Node3D.new()
	taxiway.name = "Airport_Taxiway_And_Apron"
	airport.add_child(taxiway)
	_city_solid_box(taxiway, Vector3(78.0, 0.10, 10.0), Vector3(-18.0, 0.13, -7.0), Color(0.20, 0.22, 0.23))
	_city_solid_box(taxiway, Vector3(64.0, 0.10, 32.0), Vector3(18.0, 0.13, 13.0), Color(0.23, 0.25, 0.26))
	_city_box(taxiway, Vector3(76.0, 0.028, 0.22), Vector3(-18.0, 0.20, -7.0), Color(0.94, 0.78, 0.30))
	for apron_stand_x in [-2.0, 12.0, 26.0, 40.0]:
		_city_box(taxiway, Vector3(0.22, 0.03, 13.0), Vector3(apron_stand_x, 0.205, 13.0), Color(0.92, 0.91, 0.78))
	var runway_lighting := Node3D.new()
	runway_lighting.name = "Airport_Runway_Edge_Lights"
	airport.add_child(runway_lighting)
	var runway_light_transforms: Array[Transform3D] = []
	for light_x in range(-78, 79, 12):
		for light_z in [-50.0, -26.0]:
			runway_light_transforms.append(Transform3D(Basis.IDENTITY, Vector3(float(light_x), 0.24, light_z)))
	var runway_light_material := _city_material(Color(0.74, 0.88, 1.0))
	runway_light_material.emission_enabled = true
	runway_light_material.emission = Color(0.45, 0.72, 1.0)
	runway_light_material.emission_energy_multiplier = 1.6
	_add_city_detail_multimesh(runway_lighting, Vector3(0.34, 0.20, 0.34), runway_light_material, runway_light_transforms)
	_city_solid_box(airport, Vector3(82.0, 7.0, 17.0), Vector3(22.0, 3.5, 34.0), Color(0.58, 0.66, 0.69))
	_city_box(airport, Vector3(86.0, 1.0, 20.0), Vector3(22.0, 7.3, 34.0), Color(0.12, 0.36, 0.48))
	_city_box(airport, Vector3(56.0, 3.0, 0.5), Vector3(22.0, 3.4, 25.2), Color(0.10, 0.23, 0.29))

	# Panoramic terminal glazing and a sheltered departures frontage.
	var terminal_glazing := Node3D.new()
	terminal_glazing.name = "Airport_Terminal_Glazing"
	airport.add_child(terminal_glazing)
	var terminal_glass_material: StandardMaterial3D = city_window_material
	var terminal_pane_transforms: Array[Transform3D] = []
	var terminal_mullion_transforms: Array[Transform3D] = []
	for pane_index in range(6):
		var pane_x := -2.0 + float(pane_index) * 9.6
		terminal_pane_transforms.append(Transform3D(Basis.IDENTITY, Vector3(pane_x, 3.4, 24.91)))
		terminal_mullion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(pane_x - 4.7, 3.4, 24.82)))
	terminal_mullion_transforms.append(Transform3D(Basis.IDENTITY, Vector3(22.0, 5.0, 24.82)))
	_add_city_detail_multimesh(terminal_glazing, Vector3(8.8, 2.55, 0.10), terminal_glass_material, terminal_pane_transforms)
	_add_city_detail_multimesh(terminal_glazing, Vector3(0.16, 3.2, 0.18), _city_material(Color(0.68, 0.74, 0.77)), terminal_mullion_transforms)
	_city_box(terminal_glazing, Vector3(62.0, 0.35, 4.0), Vector3(22.0, 5.3, 22.7), Color(0.19, 0.25, 0.29))
	_city_box(terminal_glazing, Vector3(62.0, 0.20, 0.22), Vector3(22.0, 5.05, 20.65), Color(0.72, 0.75, 0.76))
	_add_district_sign(terminal_glazing, "TERMINAL  •  DEPARTURES", Vector3(22.0, 7.3, 24.2), Color(0.96, 0.86, 0.55))
	for gate_x in [-2.0, 12.0, 26.0, 40.0]:
		_city_box(airport, Vector3(1.0, 3.0, 8.0), Vector3(gate_x, 1.5, 21.0), Color(0.72, 0.75, 0.76))
	# Authored high-detail airliner replaces the earlier block-built placeholder.
	var airliner := _instantiate_world_asset("Dhaka_Commercial_Airliner", airport, Vector3(-55.0, 3.0, 34.0))
	if is_instance_valid(airliner):
		airliner.name = "Airport_Authored_Commercial_Airliner"
		airliner.set_meta("aircraft_asset", "Dhaka_Commercial_Airliner")
		var aircraft_collision := StaticBody3D.new()
		var aircraft_shape := CollisionShape3D.new()
		var aircraft_box := BoxShape3D.new()
		aircraft_box.size = Vector3(42.0, 8.0, 38.0)
		aircraft_shape.shape = aircraft_box
		aircraft_shape.position.y = 0.0
		aircraft_collision.add_child(aircraft_shape)
		airliner.add_child(aircraft_collision)

	# Air traffic control tower gives the airport a distinct vertical landmark.
	var control_tower := StaticBody3D.new()
	control_tower.name = "Airport_Air_Traffic_Control_Tower"
	control_tower.position = Vector3(76.0, 0.0, 25.0)
	airport.add_child(control_tower)
	var control_collision := CollisionShape3D.new()
	var control_shape := BoxShape3D.new()
	control_shape.size = Vector3(8.0, 18.0, 8.0)
	control_collision.shape = control_shape
	control_collision.position.y = 9.0
	control_tower.add_child(control_collision)
	_city_box(control_tower, Vector3(7.0, 18.0, 7.0), Vector3(0.0, 9.0, 0.0), Color(0.48, 0.53, 0.56))
	_city_box(control_tower, Vector3(12.0, 4.0, 12.0), Vector3(0.0, 20.0, 0.0), Color(0.16, 0.29, 0.36))
	var tower_glass_material: StandardMaterial3D = city_window_material
	var tower_glass_transforms: Array[Transform3D] = []
	var tower_frame_transforms: Array[Transform3D] = []
	for pane_index in range(4):
		var pane_x := -4.2 + float(pane_index) * 2.8
		var pane_z := -4.2 + float(pane_index) * 2.8
		tower_glass_transforms.append(Transform3D(Basis.IDENTITY, Vector3(pane_x, 20.0, -6.08)))
		tower_glass_transforms.append(Transform3D(Basis.IDENTITY, Vector3(pane_x, 20.0, 6.08)))
		tower_glass_transforms.append(Transform3D(Basis.IDENTITY, Vector3(-6.08, 20.0, pane_z)))
		tower_glass_transforms.append(Transform3D(Basis.IDENTITY, Vector3(6.08, 20.0, pane_z)))
	for frame_index in range(4):
		var frame_y := 18.1 + float(frame_index) * 1.25
		tower_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, frame_y, -6.16)))
		tower_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, frame_y, 6.16)))
		tower_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(-6.16, frame_y, 0.0)))
		tower_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(6.16, frame_y, 0.0)))
	_add_city_detail_multimesh(control_tower, Vector3(2.55, 0.82, 0.10), tower_glass_material, tower_glass_transforms)
	_add_city_detail_multimesh(control_tower, Vector3(0.10, 0.08, 11.8), _city_material(Color(0.68, 0.74, 0.77)), tower_frame_transforms)
	_city_box(control_tower, Vector3(13.0, 0.65, 13.0), Vector3(0.0, 22.35, 0.0), Color(0.18, 0.22, 0.26))
	_city_box(control_tower, Vector3(0.6, 1.4, 0.6), Vector3(0.0, 23.35, 0.0), Color(0.82, 0.18, 0.08))
	_add_district_sign(airport, "DHAKA INTERNATIONAL AIRPORT", Vector3(20.0, 12.0, 48.0))

	# WEST: fictional military installation. It is a visual restricted zone, not a combat system.
	var base := Node3D.new()
	base.name = "West_Military_Base"
	base.position = Vector3(-300.0, 0.0, 0.0)
	add_child(base)
	_city_solid_box(base, Vector3(150.0, 0.12, 120.0), Vector3.ZERO, Color(0.25, 0.32, 0.24))
	for fence_x in range(-72, 73, 8):
		_city_box(base, Vector3(0.35, 2.8, 0.35), Vector3(float(fence_x), 1.4, -57.0), Color(0.30, 0.34, 0.28))
		_city_box(base, Vector3(0.35, 2.8, 0.35), Vector3(float(fence_x), 1.4, 57.0), Color(0.30, 0.34, 0.28))
	for fence_z in range(-56, 57, 8):
		_city_box(base, Vector3(0.35, 2.8, 0.35), Vector3(-72.0, 1.4, float(fence_z)), Color(0.30, 0.34, 0.28))
		_city_box(base, Vector3(0.35, 2.8, 0.35), Vector3(72.0, 1.4, float(fence_z)), Color(0.30, 0.34, 0.28))
	_city_box(base, Vector3(146.0, 0.22, 0.3), Vector3(0.0, 2.5, -57.0), Color(0.65, 0.68, 0.57))
	_city_box(base, Vector3(146.0, 0.22, 0.3), Vector3(0.0, 2.5, 57.0), Color(0.65, 0.68, 0.57))
	_city_box(base, Vector3(0.3, 0.22, 114.0), Vector3(-72.0, 2.5, 0.0), Color(0.65, 0.68, 0.57))
	_city_box(base, Vector3(0.3, 0.22, 114.0), Vector3(72.0, 2.5, 0.0), Color(0.65, 0.68, 0.57))
	_city_solid_box(base, Vector3(36.0, 8.0, 20.0), Vector3(-25.0, 4.0, -24.0), Color(0.38, 0.43, 0.34))
	_city_solid_box(base, Vector3(36.0, 8.0, 20.0), Vector3(25.0, 4.0, 24.0), Color(0.38, 0.43, 0.34))
	_city_box(base, Vector3(18.0, 1.0, 14.0), Vector3(0.0, 8.5, 0.0), Color(0.22, 0.27, 0.22))
	_city_solid_box(base, Vector3(12.0, 4.0, 9.0), Vector3(0.0, 2.0, -48.0), Color(0.48, 0.52, 0.43))
	_add_district_sign(base, "DEFENCE TRAINING AREA  •  RESTRICTED", Vector3(0.0, 13.0, -44.0), Color(0.92, 0.78, 0.35))

	# Expanded military installation: functional-feeling airfield, hangars, barracks,
	# command compound, guard towers, searchlights, vehicle bays and a staffed gate.
	var hangar := Node3D.new()
	hangar.name = "Military_Aircraft_Hangar"
	hangar.position = Vector3(0.0, 0.0, 28.0)
	base.add_child(hangar)
	_city_solid_box(hangar, Vector3(46.0, 13.0, 30.0), Vector3.ZERO, Color(0.34,0.39,0.36))
	_city_box(hangar, Vector3(48.0,1.0,32.0), Vector3(0.0,7.0,0.0), Color(0.18,0.23,0.24))
	for bay in range(5):
		var bay_x := -18.0 + float(bay)*9.0
		_city_box(hangar, Vector3(7.6,8.0,0.32), Vector3(bay_x,4.0,-15.2), Color(0.16,0.22,0.23))
		_city_box(hangar, Vector3(7.6,8.0,0.32), Vector3(bay_x,4.0,15.2), Color(0.16,0.22,0.23))
		_city_box(hangar, Vector3(0.22,8.0,29.8), Vector3(bay_x-3.8,4.0,0.0), Color(0.54,0.58,0.52))
	_city_box(hangar, Vector3(50.0,0.7,2.0), Vector3(0.0,13.2,0.0), Color(0.72,0.69,0.52))
	var barracks := Node3D.new()
	barracks.name = "Military_Barracks_And_Mess"
	barracks.position = Vector3(-48.0,0.0,24.0)
	base.add_child(barracks)
	_city_solid_box(barracks, Vector3(30.0,7.0,18.0), Vector3.ZERO, Color(0.43,0.47,0.39))
	for window_i in range(8):
		_city_box(barracks, Vector3(2.2,1.6,0.18), Vector3(-12.0+float(window_i)*3.4,4.5,-9.12), Color(0.12,0.23,0.27))
	var admin := Node3D.new()
	admin.name = "Military_Command_Administration"
	admin.position = Vector3(48.0,0.0,-26.0)
	base.add_child(admin)
	_city_solid_box(admin, Vector3(28.0,10.0,20.0), Vector3.ZERO, Color(0.39,0.44,0.39))
	_city_box(admin, Vector3(30.0,1.0,22.0), Vector3(0.0,10.5,0.0), Color(0.19,0.25,0.24))
	for tower_pos in [Vector3(-66.0,0.0,-51.0),Vector3(66.0,0.0,-51.0),Vector3(-66.0,0.0,51.0),Vector3(66.0,0.0,51.0)]:
		var watch := Node3D.new()
		watch.name = "Military_Guard_Watchtower_%02d_%02d" % [int(tower_pos.x + 66.0), int(tower_pos.z + 51.0)]
		watch.set_meta("military_guard_watchtower", true)
		watch.position = tower_pos
		base.add_child(watch)
		_city_solid_box(watch, Vector3(2.0,9.0,2.0), Vector3(0.0,4.5,0.0), Color(0.30,0.34,0.31))
		_city_box(watch, Vector3(8.0,0.6,8.0), Vector3(0.0,9.2,0.0), Color(0.20,0.27,0.25))
		_city_box(watch, Vector3(6.0,2.8,6.0), Vector3(0.0,10.8,0.0), Color(0.40,0.46,0.39))
		var searchlight := OmniLight3D.new()
		searchlight.name = "Military_Tower_Searchlight"
		searchlight.position = Vector3(0.0,12.2,0.0)
		searchlight.light_color = Color(0.78,0.86,0.70)
		searchlight.light_energy = 1.4
		searchlight.omni_range = 34.0
		searchlight.visible = false
		watch.add_child(searchlight)
		var beacon := MeshInstance3D.new()
		beacon.name = "Military_Tower_Red_Beacon"
		var beacon_mesh := SphereMesh.new()
		beacon_mesh.radius = 0.35
		beacon_mesh.height = 0.7
		beacon.mesh = beacon_mesh
		beacon.position = Vector3(0.0,12.4,0.0)
		var beacon_mat := StandardMaterial3D.new()
		beacon_mat.albedo_color = Color(0.9,0.12,0.08)
		beacon_mat.emission_enabled = true
		beacon_mat.emission = Color(1.0,0.05,0.02)
		beacon_mat.emission_energy_multiplier = 1.8
		beacon.material_override = beacon_mat
		watch.add_child(beacon)
	# Marked parade / vehicle inspection apron and helicopter landing pad.
	_city_solid_box(base, Vector3(70.0,0.18,34.0), Vector3(0.0,0.18,-5.0), Color(0.24,0.28,0.27))
	for stripe in range(9):
		_city_box(base, Vector3(0.32,0.08,28.0), Vector3(-32.0+float(stripe)*8.0,0.34,-5.0), Color(0.78,0.76,0.61))
	var helipad := Node3D.new()
	helipad.name = "Military_Helipad"
	helipad.position = Vector3(48.0,0.0,35.0)
	base.add_child(helipad)
	_city_solid_box(helipad, Vector3(28.0,0.22,28.0), Vector3.ZERO, Color(0.18,0.24,0.25))
	_city_box(helipad, Vector3(18.0,0.1,1.0), Vector3(0.0,0.18,0.0), Color(0.9,0.86,0.68))
	_city_box(helipad, Vector3(1.0,0.1,18.0), Vector3(0.0,0.18,0.0), Color(0.9,0.86,0.68))
	_city_box(helipad, Vector3(5.0,0.1,1.0), Vector3(0.0,0.18,0.0), Color(0.9,0.86,0.68))
	# Guarded vehicle checkpoint with barrier arms and inspection lanes.
	var gate := Node3D.new()
	gate.name = "Military_Main_Entry_Checkpoint"
	gate.position = Vector3(0.0,0.0,-57.0)
	base.add_child(gate)
	_city_solid_box(gate, Vector3(26.0,5.0,8.0), Vector3(0.0,2.5,-5.0), Color(0.38,0.43,0.39))
	_city_box(gate, Vector3(30.0,0.6,2.0), Vector3(0.0,5.3,-5.0), Color(0.16,0.22,0.23))
	var military_barrier_arms: Array[Node3D] = []
	for lane in [-7.0,7.0]:
		var arm := _city_box(gate, Vector3(10.0,0.25,0.25), Vector3(lane,2.0,0.0), Color(0.92,0.82,0.22))
		arm.name = "Military_Checkpoint_Barrier_Arm"
		military_barrier_arms.append(arm)
	_city_box(gate, Vector3(3.0,3.0,3.0), Vector3(-13.0,1.5,0.0), Color(0.12,0.20,0.23))
	_city_box(gate, Vector3(3.0,3.0,3.0), Vector3(13.0,1.5,0.0), Color(0.12,0.20,0.23))
	_add_district_sign(base, "MILITARY AIR STATION  •  CONTROLLED ACCESS", Vector3(0.0, 15.0, -44.0), Color(0.92, 0.78, 0.35))
	var military_security := MilitaryBaseSecurityDirector.new()
	military_security.name = "Military_Base_Security_Director"
	base.add_child(military_security)
	military_security.call("setup", self, military_barrier_arms)

	# High-value reserve bank: purpose-built heist location with a secure vault chamber.
	var reserve_bank := Node3D.new()
	reserve_bank.name = "High_Value_Reserve_Bank"
	reserve_bank.position = Vector3(300.0,0.0,80.0)
	add_child(reserve_bank)
	_city_solid_box(reserve_bank, Vector3(64.0,12.0,42.0), Vector3.ZERO, Color(0.38,0.43,0.44))
	_city_box(reserve_bank, Vector3(66.0,1.0,44.0), Vector3(0.0,12.5,0.0), Color(0.16,0.23,0.28))
	for window_index in range(10):
		_city_box(reserve_bank, Vector3(3.2,2.8,0.22), Vector3(-27.0+float(window_index)*6.0,7.2,-21.2), Color(0.10,0.24,0.30))
	_city_box(reserve_bank, Vector3(16.0,5.0,1.0), Vector3(0.0,2.5,21.2), Color(0.18,0.25,0.29))
	var vault := Node3D.new()
	vault.name = "Reserve_Bank_Vault_Chamber"
	vault.position = Vector3(12.0,0.0,0.0)
	reserve_bank.add_child(vault)
	_city_solid_box(vault, Vector3(18.0,8.0,16.0), Vector3.ZERO, Color(0.24,0.29,0.31))
	_city_box(vault, Vector3(7.0,6.0,0.8), Vector3(0.0,3.0,8.2), Color(0.10,0.15,0.18))
	_city_box(vault, Vector3(2.2,2.2,0.45), Vector3(0.0,3.0,8.75), Color(0.78,0.68,0.38))
	for cash_row in range(3):
		for cash_stack in range(4):
			_city_box(vault, Vector3(1.2,0.55,0.8), Vector3(-5.0+float(cash_stack)*3.2,1.0+float(cash_row)*0.7,-5.0), Color(0.18,0.42,0.27))
	_add_district_sign(reserve_bank, "DHAKA CENTRAL RESERVE  •  PRIVATE SECURITY", Vector3(0.0,16.0,-24.0), Color(0.86,0.78,0.48))
	var security_beacon := OmniLight3D.new()
	security_beacon.name = "Reserve_Bank_Alarm_Beacon"
	security_beacon.position = Vector3(0.0,15.0,0.0)
	security_beacon.light_color = Color(0.95,0.12,0.06)
	security_beacon.light_energy = 1.2
	security_beacon.omni_range = 22.0
	reserve_bank.add_child(security_beacon)

	# SOUTH: river port with container stacks, warehouse and quay.
	var port := Node3D.new()
	port.name = "South_River_Port"
	port.position = Vector3(0.0, 0.0, 300.0)
	add_child(port)
	_city_solid_box(port, Vector3(180.0, 0.12, 100.0), Vector3.ZERO, Color(0.34, 0.38, 0.32))
	_city_solid_box(port, Vector3(180.0, 0.25, 24.0), Vector3(0.0, 0.16, 38.0), Color(0.35, 0.37, 0.36))
	for row in range(3):
		for column in range(6):
			var container_color: Color = [Color(0.72, 0.22, 0.13), Color(0.12, 0.35, 0.58), Color(0.72, 0.58, 0.18)][(row + column) % 3]
			_city_box(port, Vector3(12.0, 5.0, 5.0), Vector3(-65.0 + float(column) * 24.0, 2.5 + float(row % 2) * 5.1, -25.0 + float(row) * 13.0), container_color)
	_city_solid_box(port, Vector3(54.0, 10.0, 28.0), Vector3(48.0, 5.0, -18.0), Color(0.46, 0.49, 0.47))
	_city_box(port, Vector3(58.0, 1.0, 32.0), Vector3(48.0, 10.5, -18.0), Color(0.17, 0.23, 0.27))
	_add_district_sign(port, "BURIGANGA FREIGHT TERMINAL", Vector3(0.0, 16.0, 5.0))

	# RIVER SURFACE: a lightweight animated shader plane continues beyond the quay.
	var river_water := Node3D.new()
	river_water.name = "Buriganga_River_Water"
	river_water.position = Vector3(0.0, 0.0, 440.0)
	add_child(river_water)
	var river_plane := PlaneMesh.new()
	river_plane.size = Vector2(220.0, 180.0)
	river_plane.subdivide_width = 32
	river_plane.subdivide_depth = 28
	var river_shader := load("res://Assets/Materials/river_water.gdshader") as Shader
	var river_material := ShaderMaterial.new()
	river_material.shader = river_shader
	var river_surface := MeshInstance3D.new()
	river_surface.name = "River_Water_Surface"
	river_surface.mesh = river_plane
	river_surface.material_override = river_material
	river_surface.position.y = 0.12
	river_water.add_child(river_surface)

	# Authored river cargo launch replaces the earlier low-detail box assembly.
	var cargo_launch := Node3D.new()
	cargo_launch.name = "Buriganga_Cargo_Launch"
	cargo_launch.position = Vector3(-38.0, 0.0, 112.0)
	port.add_child(cargo_launch)
	var cargo_launch_asset := _instantiate_world_asset("Dhaka_River_Cargo_Launch", cargo_launch)
	if is_instance_valid(cargo_launch_asset):
		cargo_launch_asset.set_meta("vessel_asset", "Dhaka_River_Cargo_Launch")
		_add_district_sign(cargo_launch, "RIVER CARGO LAUNCH", Vector3(0.0, 10.0, 0.0), Color(0.58, 0.90, 0.94))

	# A compact gantry crane frames the container yard and gives the quay a clear landmark.
	var port_crane := Node3D.new()
	port_crane.name = "River_Port_Container_Crane"
	port_crane.position = Vector3(70.0, 0.0, 20.0)
	port.add_child(port_crane)
	for leg_x in [-8.0, 8.0]:
		_city_solid_box(port_crane, Vector3(1.15, 15.0, 1.15), Vector3(leg_x, 7.5, 0.0), Color(0.86, 0.56, 0.16))
		_city_box(port_crane, Vector3(2.2, 0.45, 2.2), Vector3(leg_x, 0.25, 0.0), Color(0.18, 0.21, 0.22))
	_city_box(port_crane, Vector3(19.0, 1.25, 1.5), Vector3(0.0, 15.2, 0.0), Color(0.88, 0.59, 0.17))
	_city_box(port_crane, Vector3(3.4, 1.7, 2.6), Vector3(0.0, 14.0, 0.0), Color(0.20, 0.28, 0.31))
	for cable_x in [-2.8, 2.8]:
		_city_box(port_crane, Vector3(0.10, 4.0, 0.10), Vector3(cable_x, 11.0, 0.0), Color(0.12, 0.14, 0.15))
	_city_box(port_crane, Vector3(7.2, 0.32, 1.5), Vector3(0.0, 8.9, 0.0), Color(0.86, 0.56, 0.16))
	_add_district_sign(port_crane, "CONTAINER GANTRY", Vector3(0.0, 17.5, 0.0), Color(1.0, 0.80, 0.42))

	# NORTH: industrial estate and logistics yards.
	var industrial := Node3D.new()
	industrial.name = "North_Industrial_Estate"
	industrial.position = Vector3(0.0, 0.0, -300.0)
	add_child(industrial)
	_city_solid_box(industrial, Vector3(180.0, 0.12, 100.0), Vector3.ZERO, Color(0.37, 0.39, 0.34))
	for index in range(4):
		var factory_x := -63.0 + float(index) * 42.0
		var factory := Node3D.new()
		factory.name = "Industrial_Authored_Warehouse_%02d" % (index + 1)
		factory.position = Vector3(factory_x, 0.0, 0.0)
		industrial.add_child(factory)
		var warehouse := _instantiate_world_asset("Dhaka_Industrial_Warehouse", factory, Vector3.ZERO, Vector3(0.94, 0.82, 0.94))
		if is_instance_valid(warehouse):
			warehouse.set_meta("industrial_asset", "Dhaka_Industrial_Warehouse")
			var factory_collision_body := StaticBody3D.new()
			var factory_collision := CollisionShape3D.new()
			var factory_shape := BoxShape3D.new()
			factory_shape.size = Vector3(33.0, 9.0, 27.0)
			factory_collision.shape = factory_shape
			factory_collision.position.y = 4.5
			factory_collision_body.add_child(factory_collision)
			factory.add_child(factory_collision_body)
			if index == 0:
				_add_district_sign(factory, "NORTH LOGISTICS DEPOT", Vector3(0.0, 14.0, -15.0), Color(0.95, 0.79, 0.40))
	_add_district_sign(industrial, "NORTH INDUSTRIAL ESTATE", Vector3(0.0, 16.0, 38.0))

	# FAR EAST: low-density lakeside park and countryside edge.
	var park := Node3D.new()
	park.name = "East_Lakeside_Park"
	park.position = Vector3(300.0, 0.0, 260.0)
	add_child(park)
	_city_solid_box(park, Vector3(140.0, 0.12, 110.0), Vector3.ZERO, Color(0.20, 0.43, 0.27))
	_city_solid_box(park, Vector3(52.0, 0.10, 30.0), Vector3(28.0, 0.12, -10.0), Color(0.12, 0.40, 0.52))
	for tree_x in [-52.0, -28.0, -4.0, 20.0, 44.0, 58.0]:
		_city_box(park, Vector3(0.8, 5.0, 0.8), Vector3(tree_x, 2.5, 34.0), Color(0.30, 0.20, 0.12))
		var crown := _city_box(park, Vector3(5.0, 5.0, 5.0), Vector3(tree_x, 6.0, 34.0), Color(0.12, 0.36, 0.18))
		crown.mesh = SphereMesh.new()
	# Authored timber-and-stone pavilion turns the lakeside green into a detailed destination.
	var pavilion := Node3D.new()
	pavilion.name = "Lakeside_Authored_Pavilion"
	pavilion.position = Vector3(-34.0, 0.0, -22.0)
	park.add_child(pavilion)
	var pavilion_asset := _instantiate_world_asset("Dhaka_Lakeside_Pavilion", pavilion, Vector3.ZERO, Vector3(0.90, 0.90, 0.90))
	if is_instance_valid(pavilion_asset):
		var pavilion_body := StaticBody3D.new()
		var pavilion_collision := CollisionShape3D.new()
		var pavilion_shape := BoxShape3D.new()
		pavilion_shape.size = Vector3(20.0, 8.0, 14.0)
		pavilion_collision.shape = pavilion_shape
		pavilion_collision.position.y = 3.6
		pavilion_body.add_child(pavilion_collision)
		pavilion.add_child(pavilion_body)
	_city_solid_box(park, Vector3(5.0, 0.14, 28.0), Vector3(-34.0, 0.12, -1.0), Color(0.55, 0.57, 0.53))
	for bench_z in [-24.0, -2.0, 18.0]:
		_city_box(park, Vector3(7.0, 0.28, 1.0), Vector3(45.0, 0.62, bench_z), Color(0.30, 0.19, 0.10))
		_city_box(park, Vector3(7.0, 0.95, 0.16), Vector3(45.0, 1.15, bench_z + 0.42), Color(0.22, 0.16, 0.11))
	_build_city_streetlight(Vector3(260.0, 0.0, 240.0))
	_build_city_streetlight(Vector3(340.0, 0.0, 240.0))
	_add_district_sign(park, "LAKESIDE PARK", Vector3(0.0, 12.0, 0.0))

	# CONNECTOR NETWORK: playable roads physically bridge Metro Core and the outer regions.
	_build_metro_core_civic_plaza()
	_build_university_district()
	_build_region_connector("University_North_Connector", Vector3(0.0, 0.0, -405.0), 150.0, 12.0, true)
	_build_region_connector("Airport_Expressway_Connector", Vector3(162.5, 0.0, 0.0), 65.0, 10.0, false)
	_build_region_connector("Defence_Access_Road", Vector3(-177.5, 0.0, 0.0), 95.0, 10.0, false)
	_build_region_connector("River_Port_Arterial", Vector3(0.0, 0.0, 175.0), 150.0, 10.0, true)
	_build_region_connector("Industrial_North_Arterial", Vector3(0.0, 0.0, -175.0), 150.0, 10.0, true)
	_build_region_connector("Airport_Lakeside_Parkway", Vector3(300.0, 0.0, 140.0), 130.0, 9.0, true)
	_build_suburban_neighbourhood_belt()



func _build_university_district() -> void:
	# New northern district: a walkable campus beyond the industrial estate.
	var campus := Node3D.new()
	campus.name = "North_University_District"
	campus.position = Vector3(0.0, 0.0, -520.0)
	add_child(campus)
	_city_solid_box(campus, Vector3(210.0, 0.12, 150.0), Vector3.ZERO, Color(0.31, 0.39, 0.30))
	_city_road_surface(campus, Vector3(12.0, 0.08, 132.0), Vector3(0.0, 0.08, 0.0))
	_city_road_surface(campus, Vector3(190.0, 0.08, 10.0), Vector3(0.0, 0.09, 0.0))
	_city_road_surface(campus, Vector3(150.0, 0.08, 8.0), Vector3(0.0, 0.09, 42.0))
	for path_x in [-42.0, 42.0]:
		_city_solid_box(campus, Vector3(5.0, 0.12, 112.0), Vector3(path_x, 0.14, -3.0), Color(0.54, 0.55, 0.50))

	var main_hall := Node3D.new()
	main_hall.name = "University_Main_Hall"
	main_hall.position = Vector3(-48.0, 0.0, -28.0)
	campus.add_child(main_hall)
	_city_solid_box(main_hall, Vector3(48.0, 14.0, 30.0), Vector3(0.0, 7.0, 0.0), Color(0.68, 0.70, 0.67))
	_city_box(main_hall, Vector3(50.0, 0.65, 32.0), Vector3(0.0, 14.3, 0.0), Color(0.15, 0.25, 0.31))
	_city_box(main_hall, Vector3(18.0, 5.2, 0.18), Vector3(0.0, 6.2, 15.12), Color(0.10, 0.26, 0.34))
	for window_x in range(-20, 21, 8):
		_city_box(main_hall, Vector3(3.8, 2.4, 0.12), Vector3(float(window_x), 9.0, 15.2), Color(0.12, 0.34, 0.43))
	_city_box(main_hall, Vector3(7.0, 0.3, 3.0), Vector3(0.0, 0.2, 18.0), Color(0.30, 0.32, 0.30))
	_add_district_sign(main_hall, "NORTH DHAKA UNIVERSITY", Vector3(0.0, 17.0, 17.0), Color(0.95, 0.86, 0.55))

	var library := Node3D.new()
	library.name = "University_Library"
	library.position = Vector3(52.0, 0.0, -30.0)
	campus.add_child(library)
	_city_solid_box(library, Vector3(38.0, 11.0, 28.0), Vector3(0.0, 5.5, 0.0), Color(0.52, 0.61, 0.65))
	_city_box(library, Vector3(39.0, 0.6, 29.0), Vector3(0.0, 11.3, 0.0), Color(0.12, 0.24, 0.32))
	_city_box(library, Vector3(30.0, 5.0, 0.14), Vector3(0.0, 5.8, 14.1), Color(0.08, 0.24, 0.31))
	for window_x in [-12.0, -4.0, 4.0, 12.0]:
		_city_box(library, Vector3(5.0, 3.2, 0.10), Vector3(window_x, 6.0, 14.2), Color(0.12, 0.38, 0.48))
	_add_district_sign(library, "CENTRAL LIBRARY", Vector3(0.0, 14.0, 16.0), Color(0.55, 0.88, 1.0))

	for residence_index in range(2):
		var residence := Node3D.new()
		residence.name = "University_Residence_%d" % (residence_index + 1)
		residence.position = Vector3(-48.0 + float(residence_index) * 104.0, 0.0, 34.0)
		campus.add_child(residence)
		_city_solid_box(residence, Vector3(36.0, 10.0, 22.0), Vector3(0.0, 5.0, 0.0), Color(0.64, 0.62, 0.54))
		_city_box(residence, Vector3(37.0, 0.55, 23.0), Vector3(0.0, 10.25, 0.0), Color(0.18, 0.28, 0.32))
		for floor_index in range(3):
			for window_x in [-12.0, -4.0, 4.0, 12.0]:
				_city_box(residence, Vector3(2.8, 1.5, 0.10), Vector3(window_x, 2.4 + float(floor_index) * 2.5, 11.1), Color(0.12, 0.34, 0.40))

	var sports_ground := Node3D.new()
	sports_ground.name = "University_Sports_Ground"
	sports_ground.position = Vector3(0.0, 0.0, 82.0)
	campus.add_child(sports_ground)
	_city_solid_box(sports_ground, Vector3(96.0, 0.12, 54.0), Vector3.ZERO, Color(0.16, 0.38, 0.20))
	_city_box(sports_ground, Vector3(88.0, 0.035, 0.045), Vector3(0.0, 0.08, -23.0), Color(0.90, 0.92, 0.84))
	_city_box(sports_ground, Vector3(88.0, 0.035, 0.045), Vector3(0.0, 0.08, 23.0), Color(0.90, 0.92, 0.84))
	_city_box(sports_ground, Vector3(0.045, 0.035, 46.0), Vector3(-44.0, 0.08, 0.0), Color(0.90, 0.92, 0.84))
	_city_box(sports_ground, Vector3(0.045, 0.035, 46.0), Vector3(44.0, 0.08, 0.0), Color(0.90, 0.92, 0.84))
	_city_box(sports_ground, Vector3(0.045, 0.035, 46.0), Vector3(0.0, 0.08, 0.0), Color(0.90, 0.92, 0.84))
	for goal_x in [-1.0, 1.0]:
		var goal := Node3D.new()
		goal.name = "University_Goal_West" if goal_x < 0.0 else "University_Goal_East"
		goal.position = Vector3(goal_x * 44.0, 0.0, 0.0)
		sports_ground.add_child(goal)
		for post_z in [-3.0, 3.0]:
			_city_box(goal, Vector3(0.16, 2.8, 0.16), Vector3(0.0, 1.4, post_z), Color(0.90, 0.92, 0.86))
		_city_box(goal, Vector3(0.16, 0.16, 6.0), Vector3(0.0, 2.8, 0.0), Color(0.90, 0.92, 0.86))

	_city_road_surface(campus, Vector3(120.0, 0.08, 8.0), Vector3(0.0, 0.10, -66.0))
	var parking := Node3D.new()
	parking.name = "University_Public_Parking"
	parking.position = Vector3(78.0, 0.0, 42.0)
	campus.add_child(parking)
	_city_solid_box(parking, Vector3(30.0, 0.12, 38.0), Vector3.ZERO, Color(0.19, 0.21, 0.22))
	for slot_x in range(-12, 13, 4):
		_city_box(parking, Vector3(0.08, 0.035, 15.0), Vector3(float(slot_x), 0.09, 0.0), Color(0.88, 0.88, 0.80))
	for tree_x in [-88.0, 88.0]:
		for tree_z in [-48.0, 0.0, 48.0]:
			_build_city_tree(campus, Vector3(tree_x, 0.0, tree_z), 1.0)
	_add_district_sign(campus, "NORTH CAMPUS  •  UNIVERSITY DISTRICT", Vector3(0.0, 13.0, -68.0), Color(0.58, 0.90, 0.76))

func _build_city_major_landmarks() -> void:
	# First civic landmark pass for the Metro Core. Geometry is deliberately
	# shared/procedural; detailed art, interiors and interactions are later phases.

	# GRAND CITY MALL: a multi-level retail complex with a glazed entrance and parking forecourt.
	var mall := Node3D.new()
	mall.name = "Metro_Core_Grand_City_Mall"
	mall.position = Vector3(155.0, 0.0, 145.0)
	add_child(mall)
	_city_collision_box(mall, "Mall_Main_Building_Collision", Vector3(58.0, 19.0, 38.0), Vector3(0.0, 9.5, -3.0))
	_city_solid_box(mall, Vector3(82.0, 0.18, 58.0), Vector3(0.0, 0.0, 0.0), Color(0.25, 0.29, 0.30))
	_city_solid_box(mall, Vector3(58.0, 19.0, 38.0), Vector3(0.0, 9.5, -3.0), Color(0.58, 0.62, 0.64))
	_city_box(mall, Vector3(61.0, 1.2, 41.0), Vector3(0.0, 19.4, -3.0), Color(0.13, 0.18, 0.22))
	_city_box(mall, Vector3(38.0, 8.0, 0.45), Vector3(0.0, 7.0, 16.3), Color(0.10, 0.34, 0.43))
	_city_box(mall, Vector3(18.0, 3.0, 0.5), Vector3(0.0, 15.0, 16.55), Color(0.16, 0.43, 0.51))
	var mall_window_transforms: Array[Transform3D] = []
	var mall_vertical_mullions: Array[Transform3D] = []
	var mall_horizontal_mullions: Array[Transform3D] = []
	for floor_index in range(3):
		var floor_y := 4.0 + float(floor_index) * 5.0
		for window_x in range(-24, 25, 8):
			var pane_x := float(window_x)
			mall_window_transforms.append(Transform3D(Basis.IDENTITY, Vector3(pane_x, floor_y, 16.1)))
			for frame_x in [-2.4, 2.4]:
				mall_vertical_mullions.append(Transform3D(Basis.IDENTITY, Vector3(pane_x + frame_x, floor_y, 16.2)))
			for frame_y in [-1.2, 1.2]:
				mall_horizontal_mullions.append(Transform3D(Basis.IDENTITY, Vector3(pane_x, floor_y + frame_y, 16.2)))
	_add_city_detail_multimesh(mall, Vector3(4.8, 2.4, 0.16), city_window_material, mall_window_transforms, "Mall_Front_Glazing")
	var mall_frame_material := _city_material(Color(0.70, 0.75, 0.77))
	_add_city_detail_multimesh(mall, Vector3(0.12, 2.5, 0.18), mall_frame_material, mall_vertical_mullions, "Mall_Vertical_Mullions")
	_add_city_detail_multimesh(mall, Vector3(4.9, 0.12, 0.18), mall_frame_material, mall_horizontal_mullions, "Mall_Horizontal_Transoms")
	# A cantilevered entry canopy and paired columns create a stronger public entrance.
	_city_box(mall, Vector3(28.0, 0.65, 4.8), Vector3(0.0, 3.2, 19.0), Color(0.10, 0.23, 0.29))
	_city_box(mall, Vector3(28.5, 0.14, 0.20), Vector3(0.0, 2.84, 21.25), Color(0.82, 0.68, 0.34))
	for entry_column_x in [-12.5, 12.5]:
		_city_box(mall, Vector3(0.65, 6.0, 0.65), Vector3(entry_column_x, 3.0, 18.6), Color(0.68, 0.72, 0.73))
	var mall_entry_lighting := _city_material(Color(0.92, 0.94, 0.86))
	mall_entry_lighting.emission_enabled = true
	mall_entry_lighting.emission = Color(0.82, 0.88, 1.0)
	mall_entry_lighting.emission_energy_multiplier = 1.25
	var mall_entry_leds: Array[Transform3D] = []
	for led_index in range(9):
		mall_entry_leds.append(Transform3D(Basis.IDENTITY, Vector3(-12.0 + float(led_index) * 3.0, 2.86, 19.2)))
	_add_city_detail_multimesh(mall, Vector3(0.32, 0.12, 0.32), mall_entry_lighting, mall_entry_leds, "Mall_Entrance_LED_Downlights")
	for parking_index in range(7):
		_city_box(mall, Vector3(5.0, 0.035, 0.22), Vector3(-32.0 + float(parking_index) * 10.5, 0.12, 22.0), Color(0.86, 0.85, 0.75))
	_add_district_sign(mall, "GRAND CITY MALL", Vector3(0.0, 24.0, 18.0), Color(0.45, 0.91, 1.0))

	# METRO STADIUM: an arena bowl, pitch and four simple floodlight towers.
	var stadium := Node3D.new()
	stadium.name = "Metro_Core_Stadium"
	stadium.position = Vector3(-165.0, 0.0, 150.0)
	add_child(stadium)
	var stadium_collision := StaticBody3D.new()
	stadium_collision.name = "Stadium_Bowl_Collision"
	stadium_collision.position = Vector3(0.0, 6.5, 0.0)
	stadium.add_child(stadium_collision)
	var stadium_shape := CylinderShape3D.new()
	stadium_shape.radius = 43.0
	stadium_shape.height = 13.0
	var stadium_collision_shape := CollisionShape3D.new()
	stadium_collision_shape.shape = stadium_shape
	stadium_collision.add_child(stadium_collision_shape)
	_city_solid_box(stadium, Vector3(104.0, 0.18, 82.0), Vector3.ZERO, Color(0.28, 0.32, 0.29))
	var arena_mesh := CylinderMesh.new()
	arena_mesh.top_radius = 38.0
	arena_mesh.bottom_radius = 43.0
	arena_mesh.height = 13.0
	var arena := MeshInstance3D.new()
	arena.name = "Stadium_Outer_Bowl"
	arena.mesh = arena_mesh
	arena.position = Vector3(0.0, 6.5, 0.0)
	arena.material_override = _city_material(Color(0.48, 0.51, 0.53))
	stadium.add_child(arena)
	_city_solid_box(stadium, Vector3(43.0, 0.25, 25.0), Vector3(0.0, 13.1, 0.0), Color(0.12, 0.39, 0.19))
	_city_box(stadium, Vector3(47.0, 0.6, 29.0), Vector3(0.0, 13.45, 0.0), Color(0.07, 0.30, 0.14))
	for tower_x in [-47.0, 47.0]:
		for tower_z in [-35.0, 35.0]:
			_city_box(stadium, Vector3(0.8, 23.0, 0.8), Vector3(tower_x, 11.5, tower_z), Color(0.24, 0.27, 0.29))
			_city_box(stadium, Vector3(5.0, 0.8, 1.8), Vector3(tower_x, 23.2, tower_z), Color(0.82, 0.84, 0.76))
	_add_district_sign(stadium, "METRO CITY STADIUM", Vector3(0.0, 27.0, 42.0), Color(0.92, 0.82, 0.42))

	# Pitch markings and goal frames turn the arena bowl into a recognizable football ground.
	var pitch_details := Node3D.new()
	pitch_details.name = "Stadium_Pitch_Details"
	stadium.add_child(pitch_details)
	var pitch_line_material := _city_material(Color(0.88, 0.91, 0.84))
	var pitch_lines: Array[Transform3D] = [
		Transform3D(Basis.IDENTITY, Vector3(0.0, 13.79, -11.45)),
		Transform3D(Basis.IDENTITY, Vector3(0.0, 13.79, 11.45)),
		Transform3D(Basis.IDENTITY, Vector3(-20.45, 13.79, 0.0)),
		Transform3D(Basis.IDENTITY, Vector3(20.45, 13.79, 0.0))
	]
	_add_city_detail_multimesh(pitch_details, Vector3(40.8, 0.045, 0.14), pitch_line_material, [pitch_lines[0], pitch_lines[1]], "Pitch_Sidelines")
	_add_city_detail_multimesh(pitch_details, Vector3(0.14, 0.045, 22.9), pitch_line_material, [pitch_lines[2], pitch_lines[3]], "Pitch_End_Lines")
	_add_city_detail_multimesh(pitch_details, Vector3(0.14, 0.045, 22.9), pitch_line_material, [Transform3D(Basis.IDENTITY, Vector3(0.0, 13.79, 0.0))], "Pitch_Halfway_Line")
	var centre_circle_transforms: Array[Transform3D] = []
	for circle_segment in range(8):
		var circle_angle := float(circle_segment) * TAU / 8.0
		var circle_basis := Basis(Vector3.UP, circle_angle)
		centre_circle_transforms.append(Transform3D(circle_basis, Vector3(cos(circle_angle) * 3.5, 13.79, sin(circle_angle) * 3.5)))
	_add_city_detail_multimesh(pitch_details, Vector3(0.14, 0.045, 3.2), pitch_line_material, centre_circle_transforms, "Pitch_Centre_Circle")
	for goal_side in [-1.0, 1.0]:
		var goal := Node3D.new()
		goal.name = "West_Goal_Frame" if goal_side < 0.0 else "East_Goal_Frame"
		goal.position = Vector3(goal_side * 20.0, 0.0, 0.0)
		pitch_details.add_child(goal)
		for post_z in [-3.4, 3.4]:
			_city_box(goal, Vector3(0.18, 2.45, 0.18), Vector3(0.0, 15.0, post_z), Color(0.88, 0.91, 0.86))
		_city_box(goal, Vector3(0.18, 0.18, 6.8), Vector3(0.0, 16.2, 0.0), Color(0.88, 0.91, 0.86))
		var net_material := _city_material(Color(0.58, 0.67, 0.65))
		for net_z in [-2.6, -1.3, 0.0, 1.3, 2.6]:
			_city_box(goal, Vector3(0.08, 2.2, 0.045), Vector3(0.75, 14.95, net_z), net_material.albedo_color)
	# Emissive LED banks suggest stadium floodlights without four additional real-time light sources.
	var floodlight_material := _city_material(Color(0.92, 0.96, 1.0))
	floodlight_material.emission_enabled = true
	floodlight_material.emission = Color(0.78, 0.88, 1.0)
	floodlight_material.emission_energy_multiplier = 1.8
	var floodlight_transforms: Array[Transform3D] = []
	for tower_x in [-47.0, 47.0]:
		for tower_z in [-35.0, 35.0]:
			for lamp_index in range(3):
				floodlight_transforms.append(Transform3D(Basis.IDENTITY, Vector3(tower_x, 23.8, tower_z - 0.55 + float(lamp_index) * 0.55)))
	_add_city_detail_multimesh(stadium, Vector3(0.42, 0.38, 0.34), floodlight_material, floodlight_transforms, "Stadium_Floodlight_LED_Banks")

	# STARLIGHT CINEMA: a compact entertainment venue with a marquee frontage.
	var cinema := Node3D.new()
	cinema.name = "Metro_Core_Starlight_Cinema"
	cinema.position = Vector3(155.0, 0.0, -155.0)
	add_child(cinema)
	_city_collision_box(cinema, "Cinema_Main_Building_Collision", Vector3(34.0, 13.0, 24.0), Vector3(0.0, 6.5, -2.0))
	_city_solid_box(cinema, Vector3(52.0, 0.16, 38.0), Vector3.ZERO, Color(0.24, 0.27, 0.29))
	_city_solid_box(cinema, Vector3(34.0, 13.0, 24.0), Vector3(0.0, 6.5, -2.0), Color(0.20, 0.22, 0.27))
	_city_box(cinema, Vector3(36.0, 2.4, 1.0), Vector3(0.0, 11.0, 10.3), Color(0.55, 0.12, 0.20))
	_city_box(cinema, Vector3(19.0, 4.0, 0.7), Vector3(0.0, 15.0, 10.6), Color(0.10, 0.28, 0.38))
	for screen_x in [-11.0, 0.0, 11.0]:
		_city_box(cinema, Vector3(7.0, 4.0, 0.22), Vector3(screen_x, 6.0, 10.25), Color(0.08, 0.34, 0.43))
	_add_district_sign(cinema, "STARLIGHT CINEMA", Vector3(0.0, 19.0, 12.0), Color(1.0, 0.72, 0.42))

	# Cinematic frontage: glazed entrance doors, poster panels and an emissive marquee border.
	var cinema_front := Node3D.new()
	cinema_front.name = "Cinema_Frontage_Details"
	cinema.add_child(cinema_front)
	var cinema_glass := _city_material(Color(0.035, 0.14, 0.20))
	cinema_glass.metallic = 0.42
	cinema_glass.roughness = 0.16
	var cinema_door_transforms: Array[Transform3D] = []
	var cinema_door_frame_transforms: Array[Transform3D] = []
	for door_index in range(3):
		var door_x := -4.0 + float(door_index) * 4.0
		cinema_door_transforms.append(Transform3D(Basis.IDENTITY, Vector3(door_x, 1.8, 10.42)))
		cinema_door_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(door_x - 1.1, 1.8, 10.5)))
		cinema_door_frame_transforms.append(Transform3D(Basis.IDENTITY, Vector3(door_x + 1.1, 1.8, 10.5)))
	_add_city_detail_multimesh(cinema_front, Vector3(2.0, 3.2, 0.10), cinema_glass, cinema_door_transforms, "Cinema_Entrance_Glazing")
	_add_city_detail_multimesh(cinema_front, Vector3(0.10, 3.35, 0.16), _city_material(Color(0.72, 0.75, 0.76)), cinema_door_frame_transforms, "Cinema_Entrance_Door_Frames")
	var marquee_material := _city_material(Color(1.0, 0.54, 0.18))
	marquee_material.emission_enabled = true
	marquee_material.emission = Color(1.0, 0.31, 0.08)
	marquee_material.emission_energy_multiplier = 1.7
	var marquee_lights: Array[Transform3D] = []
	for light_index in range(19):
		marquee_lights.append(Transform3D(Basis.IDENTITY, Vector3(-17.0 + float(light_index) * 1.9, 12.35, 10.92)))
	_add_city_detail_multimesh(cinema_front, Vector3(0.32, 0.32, 0.22), marquee_material, marquee_lights, "Cinema_Marquee_LED_Border")
	_city_box(cinema_front, Vector3(24.0, 0.45, 2.4), Vector3(0.0, 4.15, 12.2), Color(0.12, 0.18, 0.23))
	for canopy_x in [-10.5, 10.5]:
		_city_box(cinema_front, Vector3(0.32, 4.0, 0.32), Vector3(canopy_x, 2.0, 12.0), Color(0.64, 0.67, 0.68))
	for poster_index in range(2):
		var poster_x := -14.0 if poster_index == 0 else 14.0
		var poster_color := Color(0.16, 0.32, 0.52) if poster_index == 0 else Color(0.54, 0.18, 0.26)
		_city_box(cinema_front, Vector3(4.4, 5.2, 0.16), Vector3(poster_x, 6.2, 10.62), poster_color)
		_city_box(cinema_front, Vector3(4.6, 0.14, 0.22), Vector3(poster_x, 8.88, 10.65), Color(0.82, 0.69, 0.42))

func _add_city_detail_multimesh(parent: Node3D, mesh_size: Vector3, material: Material, transforms: Array[Transform3D], detail_name: String = "") -> void:
	if transforms.is_empty():
		return
	var detail_mesh := BoxMesh.new()
	detail_mesh.size = mesh_size
	var detail_multimesh := MultiMesh.new()
	detail_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	detail_multimesh.mesh = detail_mesh
	detail_multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		detail_multimesh.set_instance_transform(index, transforms[index])
	var detail_instance := MultiMeshInstance3D.new()
	if not detail_name.is_empty():
		detail_instance.name = detail_name
	detail_instance.multimesh = detail_multimesh
	detail_instance.material_override = material
	parent.add_child(detail_instance)


func _add_building_visual_details(building: StaticBody3D, width: float, depth: float, height: float, facade_color: Color) -> void:
	# Shared MultiMesh batches keep added facade detail to a few draw calls per building.
	var band_transforms: Array[Transform3D] = []
	var column_transforms: Array[Transform3D] = []
	var side_window_transforms: Array[Transform3D] = []
	var side_frame_verticals: Array[Transform3D] = []
	var side_frame_horizontals: Array[Transform3D] = []
	var rear_window_transforms: Array[Transform3D] = []
	var rear_frame_verticals: Array[Transform3D] = []
	var rear_frame_horizontals: Array[Transform3D] = []
	var rear_band_transforms: Array[Transform3D] = []
	var front_frame_verticals: Array[Transform3D] = []
	var front_frame_horizontals: Array[Transform3D] = []
	var balcony_slabs: Array[Transform3D] = []
	var balcony_posts: Array[Transform3D] = []
	var balcony_rails: Array[Transform3D] = []
	var ac_unit_transforms: Array[Transform3D] = []
	var ac_vent_transforms: Array[Transform3D] = []
	var solar_panel_transforms: Array[Transform3D] = []
	var solar_frame_transforms: Array[Transform3D] = []
	var antenna_mast_transforms: Array[Transform3D] = []
	var antenna_crossbar_transforms: Array[Transform3D] = []
	var clothesline_post_transforms: Array[Transform3D] = []
	var clothesline_rail_transforms: Array[Transform3D] = []
	var rooftop_cloth_transforms: Array[Transform3D] = []
	var floor_count := maxi(1, int(floor((height - 1.0) / 3.1)))
	for floor_index in range(floor_count):
		var floor_y := 2.9 + float(floor_index) * 3.1
		if floor_y >= height - 0.25:
			continue
		band_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y, -depth * 0.5 - 0.12)))
		rear_band_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y, depth * 0.5 + 0.12)))
		for side_z in [-1.0, 1.0]:
			var side_window_z: float = float(side_z) * depth * 0.24
			side_window_transforms.append(Transform3D(Basis.IDENTITY, Vector3(width * 0.5 + 0.065, floor_y - 0.65, side_window_z)))
			side_window_transforms.append(Transform3D(Basis.IDENTITY, Vector3(-width * 0.5 - 0.065, floor_y - 0.65, side_window_z)))
			for side_x in [-1.0, 1.0]:
				var side_window_x: float = float(side_x) * (width * 0.5 + 0.13)
				side_frame_verticals.append(Transform3D(Basis.IDENTITY, Vector3(side_window_x, floor_y - 0.65, side_window_z - 0.78)))
				side_frame_verticals.append(Transform3D(Basis.IDENTITY, Vector3(side_window_x, floor_y - 0.65, side_window_z + 0.78)))
				side_frame_horizontals.append(Transform3D(Basis.IDENTITY, Vector3(side_window_x, floor_y - 1.38, side_window_z)))
				side_frame_horizontals.append(Transform3D(Basis.IDENTITY, Vector3(side_window_x, floor_y + 0.08, side_window_z)))
		var window_y := 2.2 + float(floor_index) * 3.0
		if window_y > height - 1.0:
			continue
		for window_index in range(3):
			var window_x := -width * 0.32 + float(window_index) * width * 0.32
			var front_z := -depth * 0.5 - 0.125
			# External AC condensers are common on Dhaka apartment facades; stagger them to avoid visual repetition.
			if floor_index % 2 == 1 and window_index != 1 and width >= 9.0:
				var ac_position := Vector3(window_x, window_y - 1.12, front_z - 0.18)
				ac_unit_transforms.append(Transform3D(Basis.IDENTITY, ac_position))
				for vent_index in range(3):
					ac_vent_transforms.append(Transform3D(Basis.IDENTITY, ac_position + Vector3(-0.22 + float(vent_index) * 0.22, 0.0, -0.19)))
			front_frame_verticals.append(Transform3D(Basis.IDENTITY, Vector3(window_x - 0.78, window_y, front_z)))
			front_frame_verticals.append(Transform3D(Basis.IDENTITY, Vector3(window_x + 0.78, window_y, front_z)))
			front_frame_horizontals.append(Transform3D(Basis.IDENTITY, Vector3(window_x, window_y - 0.73, front_z)))
			front_frame_horizontals.append(Transform3D(Basis.IDENTITY, Vector3(window_x, window_y + 0.73, front_z)))
			var rear_z := depth * 0.5 + 0.125
			rear_window_transforms.append(Transform3D(Basis.IDENTITY, Vector3(window_x, window_y, rear_z)))
			rear_frame_verticals.append(Transform3D(Basis.IDENTITY, Vector3(window_x - 0.78, window_y, rear_z + 0.035)))
			rear_frame_verticals.append(Transform3D(Basis.IDENTITY, Vector3(window_x + 0.78, window_y, rear_z + 0.035)))
			rear_frame_horizontals.append(Transform3D(Basis.IDENTITY, Vector3(window_x, window_y - 0.73, rear_z + 0.035)))
			rear_frame_horizontals.append(Transform3D(Basis.IDENTITY, Vector3(window_x, window_y + 0.73, rear_z + 0.035)))
		# A central balcony on alternating floors adds a recognizable Dhaka apartment detail.
		if floor_index % 2 == 0 and width >= 9.0:
			var balcony_z := -depth * 0.5 - 0.62
			balcony_slabs.append(Transform3D(Basis.IDENTITY, Vector3(0.0, window_y - 0.98, balcony_z)))
			balcony_posts.append(Transform3D(Basis.IDENTITY, Vector3(-1.12, window_y - 0.48, balcony_z - 0.30)))
			balcony_posts.append(Transform3D(Basis.IDENTITY, Vector3(0.0, window_y - 0.48, balcony_z - 0.30)))
			balcony_posts.append(Transform3D(Basis.IDENTITY, Vector3(1.12, window_y - 0.48, balcony_z - 0.30)))
			balcony_rails.append(Transform3D(Basis.IDENTITY, Vector3(0.0, window_y - 0.12, balcony_z - 0.30)))
			balcony_rails.append(Transform3D(Basis.IDENTITY, Vector3(-1.12, window_y - 0.12, balcony_z + 0.10)))
			balcony_rails.append(Transform3D(Basis.IDENTITY, Vector3(1.12, window_y - 0.12, balcony_z + 0.10)))
	for side_x in [-1.0, 1.0]:
		column_transforms.append(Transform3D(Basis.IDENTITY, Vector3(side_x * (width * 0.5 - 0.18), height * 0.5, -depth * 0.5 - 0.12)))
	var trim_material := _city_material(Color(0.20, 0.23, 0.26))
	var frame_material := _city_material(Color(0.68, 0.71, 0.70))
	var balcony_material := _city_material(Color(0.32, 0.36, 0.38))
	var ac_material := _city_material(Color(0.72, 0.75, 0.76))
	var ac_vent_material := _city_material(Color(0.18, 0.22, 0.24))
	var solar_material := _city_material(Color(0.035, 0.12, 0.18))
	solar_material.metallic = 0.58
	solar_material.roughness = 0.24
	var solar_frame_material := _city_material(Color(0.48, 0.53, 0.56))
	var antenna_material := _city_material(Color(0.24, 0.28, 0.30))
	var clothesline_material := _city_material(Color(0.42, 0.46, 0.47))
	var rooftop_cloth_material := _city_material(Color(0.72, 0.43, 0.31))
	# A small rooftop solar array adds a practical, locally familiar silhouette.
	if width >= 9.0 and depth >= 9.0:
		for panel_index in range(2):
			var panel_position := Vector3(-1.75 + float(panel_index) * 3.5, height + 0.66, depth * 0.23)
			solar_panel_transforms.append(Transform3D(Basis.IDENTITY, panel_position))
			for edge_x in [-0.74, 0.74]:
				solar_frame_transforms.append(Transform3D(Basis.IDENTITY, panel_position + Vector3(edge_x, 0.055, 0.0)))
			solar_frame_transforms.append(Transform3D(Basis.IDENTITY, panel_position + Vector3(0.0, 0.055, -0.48)))
			solar_frame_transforms.append(Transform3D(Basis.IDENTITY, panel_position + Vector3(0.0, 0.055, 0.48)))
		# A compact rooftop TV antenna adds another familiar Dhaka skyline detail.
		var antenna_position := Vector3(width * 0.32, height + 1.55, depth * 0.36)
		antenna_mast_transforms.append(Transform3D(Basis.IDENTITY, antenna_position))
		antenna_crossbar_transforms.append(Transform3D(Basis.IDENTITY, antenna_position + Vector3(0.0, 0.22, 0.0)))
		antenna_crossbar_transforms.append(Transform3D(Basis.IDENTITY, antenna_position + Vector3(0.0, 0.62, 0.0)))
	# A small rooftop clothesline gives larger residential blocks a lived-in silhouette.
	if width >= 11.0 and depth >= 9.0 and height >= 9.0:
		var line_center := Vector3(-width * 0.22, height + 1.35, -depth * 0.34)
		for post_x in [-1.85, 1.85]:
			clothesline_post_transforms.append(Transform3D(Basis.IDENTITY, line_center + Vector3(post_x, 0.42, 0.0)))
		clothesline_rail_transforms.append(Transform3D(Basis.IDENTITY, line_center + Vector3(0.0, 0.84, 0.0)))
		for cloth_index in range(4):
			var cloth_x := -1.35 + float(cloth_index) * 0.9
			rooftop_cloth_transforms.append(Transform3D(Basis.IDENTITY, line_center + Vector3(cloth_x, 0.25, 0.0)))
	var glass_material := _city_material(Color(0.055, 0.16, 0.23))
	glass_material.metallic = 0.32
	glass_material.roughness = 0.18
	glass_material.clearcoat_enabled = true
	glass_material.clearcoat = 0.45
	_add_city_detail_multimesh(building, Vector3(width + 0.16, 0.075, 0.14), trim_material, band_transforms)
	_add_city_detail_multimesh(building, Vector3(0.16, height - 0.4, 0.14), trim_material, column_transforms)
	_add_city_detail_multimesh(building, Vector3(0.10, 1.22, 1.45), glass_material, side_window_transforms)
	_add_city_detail_multimesh(building, Vector3(0.16, 1.48, 0.10), frame_material, side_frame_verticals, "SideFacadeVerticalFrames")
	_add_city_detail_multimesh(building, Vector3(0.16, 0.10, 1.62), frame_material, side_frame_horizontals, "SideFacadeHorizontalFrames")
	_add_city_detail_multimesh(building, Vector3(0.10, 1.48, 0.16), frame_material, front_frame_verticals)
	_add_city_detail_multimesh(building, Vector3(1.45, 1.22, 0.10), glass_material, rear_window_transforms, "RearFacadeWindows")
	_add_city_detail_multimesh(building, Vector3(0.10, 1.48, 0.16), frame_material, rear_frame_verticals, "RearFacadeVerticalFrames")
	_add_city_detail_multimesh(building, Vector3(1.62, 0.10, 0.16), frame_material, rear_frame_horizontals, "RearFacadeHorizontalFrames")
	_add_city_detail_multimesh(building, Vector3(width + 0.16, 0.075, 0.14), trim_material, rear_band_transforms, "RearFacadeFloorBands")
	_add_city_detail_multimesh(building, Vector3(1.62, 0.10, 0.16), frame_material, front_frame_horizontals)
	_add_city_detail_multimesh(building, Vector3(2.55, 0.12, 0.92), balcony_material, balcony_slabs)
	_add_city_detail_multimesh(building, Vector3(0.075, 0.72, 0.075), balcony_material, balcony_posts)
	_add_city_detail_multimesh(building, Vector3(2.40, 0.075, 0.075), balcony_material, balcony_rails)
	_add_city_detail_multimesh(building, Vector3(0.075, 0.075, 0.72), balcony_material, balcony_rails)
	_add_city_detail_multimesh(building, Vector3(0.82, 0.48, 0.38), ac_material, ac_unit_transforms)
	_add_city_detail_multimesh(building, Vector3(0.055, 0.28, 0.035), ac_vent_material, ac_vent_transforms)
	_add_city_detail_multimesh(building, Vector3(1.48, 0.09, 0.96), solar_material, solar_panel_transforms)
	_add_city_detail_multimesh(building, Vector3(0.055, 0.045, 1.02), solar_frame_material, solar_frame_transforms)
	_add_city_detail_multimesh(building, Vector3(0.065, 2.0, 0.065), antenna_material, antenna_mast_transforms)
	_add_city_detail_multimesh(building, Vector3(0.92, 0.055, 0.055), antenna_material, antenna_crossbar_transforms)
	_add_city_detail_multimesh(building, Vector3(0.065, 0.88, 0.065), clothesline_material, clothesline_post_transforms)
	_add_city_detail_multimesh(building, Vector3(3.9, 0.045, 0.045), clothesline_material, clothesline_rail_transforms)
	_add_city_detail_multimesh(building, Vector3(0.62, 0.78, 0.035), rooftop_cloth_material, rooftop_cloth_transforms)
	# Roof parapet caps and facade color accents make each block read as a finished building.
	_city_box(building, Vector3(width + 0.42, 0.18, depth + 0.42), Vector3(0.0, height + 0.50, 0.0), Color(0.27, 0.29, 0.31))
	# Larger apartment roofs get a compact stair-access room, common on local mid-rise buildings.
	if width >= 9.0 and depth >= 9.0 and height >= 12.0:
		var access_x := width * 0.27
		var access_z := -depth * 0.20
		var access_material := _city_material(Color(0.66, 0.65, 0.60))
		var access_trim := _city_material(Color(0.24, 0.28, 0.30))
		_city_box(building, Vector3(2.9, 2.35, 2.7), Vector3(access_x, height + 1.72, access_z), access_material.albedo_color)
		_city_box(building, Vector3(3.05, 0.16, 2.85), Vector3(access_x, height + 2.97, access_z), access_trim.albedo_color)
		_city_box(building, Vector3(0.88, 1.65, 0.10), Vector3(access_x, height + 1.35, access_z - 1.38), access_trim.albedo_color)
		_city_box(building, Vector3(0.16, 0.16, 0.16), Vector3(access_x + 0.28, height + 1.32, access_z - 1.46), Color(0.78, 0.58, 0.22))
	var accent := facade_color.lightened(0.16)
	_city_box(building, Vector3(width * 0.72, 0.12, 0.16), Vector3(0.0, 1.05, -depth * 0.5 - 0.14), accent)


func _build_city_building(world_position: Vector3, width: float, depth: float, height: float, facade_color: Color, is_shop: bool) -> void:
	var building := StaticBody3D.new()
	building.name = "Shop_Building" if is_shop and not interactive_shop_created else "Commercial_Building" if is_shop else "City_Apartment_Building"
	building.position = world_position
	add_child(building)
	if is_shop and not interactive_shop_created:
		interactive_shop_created = true
		_build_enterable_shop_structure(building, width, depth, height, facade_color)
		_prepare_building_weather_materials(building)
		return

	var collision := CollisionShape3D.new()
	var collision_shape := BoxShape3D.new()
	collision_shape.size = Vector3(width, height, depth)
	collision.position.y = height * 0.5
	collision.shape = collision_shape
	building.add_child(collision)

	# Initialize the shared emissive glazing material before authored building modules bypass the procedural facade path.
	if city_window_material == null:
		city_window_material = StandardMaterial3D.new()
		city_window_material.albedo_color = Color(0.10, 0.22, 0.31)
		city_window_material.metallic = 0.25
		city_window_material.roughness = 0.2
		city_window_material.emission_enabled = true
		city_window_material.emission = Color(1.0, 0.68, 0.32)
		city_window_material.emission_energy_multiplier = 0.0
		city_window_materials.append(city_window_material)

	# Use authored modular architecture for non-interactive buildings; keep a simple collision proxy.
	var architecture_asset := "Dhaka_Office_Tower" if height >= 24.0 else "Dhaka_Apartment_Block"
	var architecture_scale := Vector3(width / 14.0, height / 30.0, depth / 12.0) if architecture_asset == "Dhaka_Office_Tower" else Vector3(width / 12.0, height / 18.0, depth / 10.0)
	var authored_building := _instantiate_world_asset(architecture_asset, building, Vector3.ZERO, architecture_scale)
	if authored_building != null:
		_prepare_building_weather_materials(authored_building)
		return

	var facade_mesh := _city_box(building, Vector3(width, height, depth), Vector3(0.0, height * 0.5, 0.0), facade_color)
	facade_mesh.name = "Architecture_Facade_Main"
	var facade_shader := load("res://Assets/Materials/architecture_facade.gdshader") as Shader
	if facade_shader != null:
		var facade_material := ShaderMaterial.new()
		facade_material.shader = facade_shader
		facade_material.set_shader_parameter("base_color", facade_color)
		facade_material.set_shader_parameter("detail_scale", 0.82)
		facade_mesh.material_override = facade_material
	_city_box(building, Vector3(width + 0.35, 0.42, depth + 0.35), Vector3(0.0, height + 0.21, 0.0), Color(0.22, 0.25, 0.29))
	_build_rooftop_water_tank(building, width, depth, height)

	# Repeated front windows create a readable multi-storey facade.
	var floors := maxi(2, int(floor((height - 1.0) / 3.2)))
	for floor_index in range(floors):
		var window_y := 2.2 + float(floor_index) * 3.0
		if window_y > height - 1.0:
			continue
		for window_index in range(3):
			var window_x := -width * 0.32 + float(window_index) * width * 0.32
			var glass := _city_box(building, Vector3(1.45, 1.35, 0.10), Vector3(window_x, window_y, -depth * 0.5 - 0.06), Color(0.10, 0.22, 0.31))
			# Reuse one emissive material across all city windows to keep mobile memory low.
			if city_window_material == null:
				city_window_material = StandardMaterial3D.new()
				city_window_material.albedo_color = Color(0.10, 0.22, 0.31)
				city_window_material.metallic = 0.25
				city_window_material.roughness = 0.2
				city_window_material.emission_enabled = true
				city_window_material.emission = Color(1.0, 0.68, 0.32)
				city_window_material.emission_energy_multiplier = 0.0
				city_window_materials.append(city_window_material)
			glass.material_override = city_window_material

	# A visible entrance is a future hook for the reusable interior/door interaction system.
	_city_box(building, Vector3(1.55, 2.45, 0.12), Vector3(0.0, 1.23, -depth * 0.5 - 0.09), Color(0.16, 0.12, 0.09))
	if is_shop:
		_city_box(building, Vector3(width * 0.72, 0.75, 0.18), Vector3(0.0, 3.15, -depth * 0.5 - 0.10), Color(0.12, 0.34, 0.43))
		_city_box(building, Vector3(width * 0.78, 0.16, 0.35), Vector3(0.0, 2.55, -depth * 0.5 - 0.18), Color(0.86, 0.56, 0.20))
	_add_building_visual_details(building, width, depth, height, facade_color)



func _build_rooftop_water_tank(building: StaticBody3D, width: float, depth: float, height: float) -> void:
	# Dhaka-inspired rooftop water tank: lightweight visual geometry with no extra physics.
	var tank_x := -width * 0.22
	var tank_z := depth * 0.12
	var roof_y := height + 0.42
	var support_material := _city_material(Color(0.24, 0.27, 0.29))
	var tank_material := _city_material(Color(0.075, 0.19, 0.22))
	tank_material.roughness = 0.48
	var lid_material := _city_material(Color(0.16, 0.27, 0.29))
	lid_material.roughness = 0.38
	for x_side in [-1.0, 1.0]:
		for z_side in [-1.0, 1.0]:
			_city_box(building, Vector3(0.12, 0.92, 0.12), Vector3(tank_x + x_side * 0.68, roof_y + 0.46, tank_z + z_side * 0.68), Color(0.24, 0.27, 0.29))
	if city_tank_mesh == null:
		city_tank_mesh = CylinderMesh.new()
		city_tank_mesh.top_radius = 0.92
		city_tank_mesh.bottom_radius = 0.92
		city_tank_mesh.height = 1.58
	var tank := MeshInstance3D.new()
	tank.name = "Rooftop_Water_Tank"
	tank.mesh = city_tank_mesh
	tank.position = Vector3(tank_x, roof_y + 1.42, tank_z)
	tank.material_override = tank_material
	building.add_child(tank)
	if city_tank_lid_mesh == null:
		city_tank_lid_mesh = CylinderMesh.new()
		city_tank_lid_mesh.top_radius = 0.98
		city_tank_lid_mesh.bottom_radius = 0.98
		city_tank_lid_mesh.height = 0.12
	var lid := MeshInstance3D.new()
	lid.mesh = city_tank_lid_mesh
	lid.position = Vector3(tank_x, roof_y + 2.25, tank_z)
	lid.material_override = lid_material
	building.add_child(lid)
	# A short outlet pipe makes the rooftop silhouette less box-like.
	if city_tank_pipe_mesh == null:
		city_tank_pipe_mesh = CylinderMesh.new()
		city_tank_pipe_mesh.top_radius = 0.055
		city_tank_pipe_mesh.bottom_radius = 0.055
		city_tank_pipe_mesh.height = 0.72
	var pipe := MeshInstance3D.new()
	pipe.mesh = city_tank_pipe_mesh
	pipe.rotation.x = PI * 0.5
	pipe.position = Vector3(tank_x, roof_y + 0.98, tank_z - 0.94)
	pipe.material_override = support_material
	building.add_child(pipe)


func _build_enterable_shop_structure(building: StaticBody3D, width: float, depth: float, height: float, facade_color: Color) -> void:
	# First true interior vertical slice: open doorway, walkable floor, walls and shop fixtures.
	var wall_height := 3.4
	var wall_thickness := 0.35
	var door_width := 2.0
	var front_z := -depth * 0.5
	shop_entrance_position = building.to_global(Vector3(0.0, 0.0, front_z - 0.9))
	shop_counter_position = building.to_global(Vector3(0.0, 0.0, -2.8))
	_solid_box(building, Vector3(width, 0.22, depth), Vector3(0.0, 0.0, 0.0), Color(0.34, 0.31, 0.27))
	_solid_box(building, Vector3(wall_thickness, wall_height, depth), Vector3(-width * 0.5, wall_height * 0.5, 0.0), facade_color)
	_solid_box(building, Vector3(wall_thickness, wall_height, depth), Vector3(width * 0.5, wall_height * 0.5, 0.0), facade_color)
	_solid_box(building, Vector3(width, wall_height, wall_thickness), Vector3(0.0, wall_height * 0.5, depth * 0.5), facade_color)
	var side_width := (width - door_width) * 0.5
	_solid_box(building, Vector3(side_width, wall_height, wall_thickness), Vector3(-(door_width + side_width) * 0.5, wall_height * 0.5, front_z), facade_color)
	_solid_box(building, Vector3(side_width, wall_height, wall_thickness), Vector3((door_width + side_width) * 0.5, wall_height * 0.5, front_z), facade_color)
	_solid_box(building, Vector3(door_width, 0.9, wall_thickness), Vector3(0.0, wall_height - 0.45, front_z), facade_color)
	# Upper building mass preserves the skyline while leaving a usable ground-floor interior.
	var upper_height := maxf(1.0, height - wall_height)
	_solid_box(building, Vector3(width, upper_height, depth), Vector3(0.0, wall_height + upper_height * 0.5, 0.0), facade_color)
	_solid_box(building, Vector3(width + 0.35, 0.42, depth + 0.35), Vector3(0.0, height + 0.21, 0.0), Color(0.22, 0.25, 0.29))
	# High-contrast sign makes the one enterable shop easy to identify.
	var shop_sign := Label3D.new()
	shop_sign.text = "OPEN SHOP"
	shop_sign.font_size = 64
	shop_sign.position = Vector3(0.0, 3.0, front_z - 0.25)
	shop_sign.modulate = Color(1.0, 0.78, 0.18)
	shop_sign.outline_size = 12
	shop_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	building.add_child(shop_sign)

	# Brighter streetfront: a shallow striped awning, framed display glazing and two sturdy supports.
	var streetfront := Node3D.new()
	streetfront.name = "Shop_Streetfront_Details"
	building.add_child(streetfront)
	var awning_material := _city_material(Color(0.08, 0.28, 0.30))
	var awning_trim := _city_material(Color(0.88, 0.67, 0.30))
	var shop_glass := _city_material(Color(0.045, 0.18, 0.23))
	shop_glass.metallic = 0.38
	shop_glass.roughness = 0.16
	_city_box(streetfront, Vector3(width + 0.75, 0.28, 1.35), Vector3(0.0, 3.72, front_z - 0.72), awning_material.albedo_color)
	_city_box(streetfront, Vector3(width + 0.85, 0.12, 0.16), Vector3(0.0, 3.52, front_z - 1.34), awning_trim.albedo_color)
	for stripe_index in range(7):
		var stripe_x := -width * 0.42 + float(stripe_index) * width * 0.14
		var stripe_color := Color(0.88, 0.78, 0.55) if stripe_index % 2 == 0 else Color(0.10, 0.36, 0.38)
		_city_box(streetfront, Vector3(0.78, 0.055, 1.12), Vector3(stripe_x, 3.88, front_z - 0.73), stripe_color)
	for support_x in [-width * 0.5 + 0.45, width * 0.5 - 0.45]:
		_city_box(streetfront, Vector3(0.18, 3.25, 0.18), Vector3(support_x, 1.62, front_z - 1.08), awning_trim.albedo_color)
	for display_x in [-3.55, 3.55]:
		_city_box(streetfront, Vector3(2.55, 1.58, 0.10), Vector3(display_x, 1.82, front_z - 0.22), shop_glass.albedo_color).material_override = shop_glass
		_city_box(streetfront, Vector3(2.72, 0.12, 0.16), Vector3(display_x, 1.02, front_z - 0.30), awning_trim.albedo_color)
		_city_box(streetfront, Vector3(2.72, 0.12, 0.16), Vector3(display_x, 2.62, front_z - 0.30), awning_trim.albedo_color)
		for frame_x in [-1.31, 1.31]:
			_city_box(streetfront, Vector3(0.12, 1.72, 0.16), Vector3(display_x + frame_x, 1.82, front_z - 0.30), awning_trim.albedo_color)
	# A compact warm strip light illuminates the entrance without adding multiple point lights.
	var canopy_light := OmniLight3D.new()
	canopy_light.name = "Shop_Canopy_Light"
	canopy_light.position = Vector3(0.0, 3.3, front_z - 0.95)
	canopy_light.light_color = Color(1.0, 0.72, 0.42)
	canopy_light.light_energy = 0.55
	canopy_light.omni_range = 5.5
	streetfront.add_child(canopy_light)

	# Door pivots from its left edge and swings inward when opened.
	shop_door_pivot = Node3D.new()
	shop_door_pivot.position = Vector3(-door_width * 0.5, 0.0, front_z - 0.12)
	building.add_child(shop_door_pivot)
	var door_body := StaticBody3D.new()
	shop_door_pivot.add_child(door_body)
	_box(door_body, Vector3(door_width, 2.4, 0.16), Vector3(door_width * 0.5, 1.2, 0.0), Color(0.20, 0.12, 0.07))
	var door_collision := CollisionShape3D.new()
	var door_shape := BoxShape3D.new()
	door_shape.size = Vector3(door_width, 2.4, 0.16)
	door_collision.shape = door_shape
	door_collision.position = Vector3(door_width * 0.5, 1.2, 0.0)
	door_body.add_child(door_collision)
	# Basic interior fixtures make the shop visibly usable rather than an empty shell.
	_box(building, Vector3(3.8, 1.05, 0.85), Vector3(0.0, 0.62, -1.6), Color(0.34, 0.20, 0.11))
	_box(building, Vector3(3.9, 1.7, 0.55), Vector3(-4.35, 1.0, 1.0), Color(0.25, 0.29, 0.32))
	_box(building, Vector3(3.9, 1.7, 0.55), Vector3(4.35, 1.0, 1.0), Color(0.25, 0.29, 0.32))
	_box(building, Vector3(0.9, 0.7, 0.65), Vector3(0.0, 1.0, -2.0), Color(0.12, 0.32, 0.38))
	_box(building, Vector3(1.0, 0.08, 0.72), Vector3(0.0, 1.38, -2.0), Color(0.12, 0.16, 0.18))
	# A simple shopkeeper stands behind the counter as a recognizable interior character.
	var shopkeeper := Node3D.new()
	shopkeeper.name = "Shopkeeper"
	shopkeeper.position = Vector3(0.0, 0.0, 0.35)
	building.add_child(shopkeeper)
	_character_capsule(shopkeeper, 0.28, 0.92, Vector3(0.0, 1.18, 0.0), Color(0.18, 0.32, 0.52))
	_character_sphere(shopkeeper, 0.19, Vector3(0.0, 1.82, 0.0), Color(0.66, 0.48, 0.34))
	_character_capsule(shopkeeper, 0.085, 0.62, Vector3(-0.34, 1.20, 0.0), Color(0.18, 0.32, 0.52))
	_character_capsule(shopkeeper, 0.085, 0.62, Vector3(0.34, 1.20, 0.0), Color(0.18, 0.32, 0.52))
	var shop_light := OmniLight3D.new()
	shop_light.position = Vector3(0.0, 3.0, -1.0)
	shop_light.light_color = Color(1.0, 0.82, 0.58)
	shop_light.light_energy = 1.35
	shop_light.omni_range = 9.0
	building.add_child(shop_light)
	# Small, colorful stock on both shelves makes the shop feel stocked and readable.
	var product_colors: Array[Color] = [
		Color(0.12, 0.58, 0.88), Color(0.88, 0.24, 0.16),
		Color(0.92, 0.72, 0.12), Color(0.20, 0.68, 0.34)
	]
	for shelf_x in [-4.35, 4.35]:
		for product_index in range(4):
			var product_x: float = float(shelf_x) - 1.35 + float(product_index) * 0.9
			var product_color: Color = product_colors[product_index]
			_box(building, Vector3(0.48, 0.48, 0.34), Vector3(product_x, 2.08, 0.72), product_color)
			_box(building, Vector3(0.52, 0.08, 0.38), Vector3(product_x, 2.36, 0.72), Color(0.88, 0.88, 0.82))
	_box(building, Vector3(width + 0.35, 0.42, depth + 0.35), Vector3(0.0, height + 0.21, 0.0), Color(0.22, 0.25, 0.29))


func _build_character_homes() -> void:
	# Three persistent personal homes. Open front entrances let the player walk inside.
	var facade_colors: Array[Color] = [Color(0.64, 0.48, 0.36), Color(0.36, 0.48, 0.60), Color(0.48, 0.56, 0.40)]
	var trim_colors: Array[Color] = [Color(0.22, 0.13, 0.09), Color(0.12, 0.18, 0.25), Color(0.17, 0.22, 0.14)]
	var home_interior_assets: Array[String] = ["Dhaka_Home_Interior_Bedroom", "Dhaka_Home_Interior_Living", "Dhaka_Home_Interior_Dining"]
	for i in range(3):
		var home := Node3D.new()
		home.name = "Home_" + character_names[i]
		home.position = character_home_positions[i]
		add_child(home)
		character_home_nodes.append(home)
		var facade: Color = facade_colors[i]
		var trim: Color = trim_colors[i]
		_solid_box(home, Vector3(10.0, 0.22, 8.0), Vector3(0, 0.11, 0), Color(0.34, 0.32, 0.28))
		_solid_box(home, Vector3(10.0, 3.2, 0.28), Vector3(0, 1.72, 3.86), facade)
		_solid_box(home, Vector3(0.28, 3.2, 8.0), Vector3(-4.86, 1.72, 0), facade)
		_solid_box(home, Vector3(0.28, 3.2, 8.0), Vector3(4.86, 1.72, 0), facade)
		_solid_box(home, Vector3(3.65, 3.2, 0.28), Vector3(-3.12, 1.72, -3.86), facade)
		_solid_box(home, Vector3(3.65, 3.2, 0.28), Vector3(3.12, 1.72, -3.86), facade)
		_solid_box(home, Vector3(10.0, 0.28, 8.0), Vector3(0, 3.36, 0), trim)
		_box(home, Vector3(1.6, 2.8, 0.12), Vector3(0, 1.48, -3.98), trim)
		_box(home, Vector3(1.35, 2.45, 0.08), Vector3(0, 1.42, -4.06), Color(0.42, 0.25, 0.14))
		_box(home, Vector3(1.5, 0.12, 0.12), Vector3(0, 2.75, -4.08), Color(0.85, 0.72, 0.42))
		for side in [-1.0, 1.0]:
			_box(home, Vector3(1.35, 1.15, 0.10), Vector3(side * 3.1, 2.0, -4.04), Color(0.30, 0.58, 0.72))
			_box(home, Vector3(1.48, 0.12, 0.16), Vector3(side * 3.1, 2.0, -4.12), trim)
			_box(home, Vector3(0.12, 1.28, 0.16), Vector3(side * 3.1, 2.0, -4.12), trim)
		var legacy_bed := _box(home, Vector3(2.3, 0.48, 1.2), Vector3(-2.7, 0.42, 1.9), Color(0.25, 0.20, 0.17) if i == 0 else Color(0.18, 0.22, 0.28))
		var legacy_table := _box(home, Vector3(2.0, 0.18, 1.0), Vector3(2.5, 0.72, 1.6), Color(0.46, 0.34, 0.22))
		var legacy_table_top := _box(home, Vector3(1.35, 0.18, 0.75), Vector3(2.5, 0.9, 1.6), Color(0.72, 0.66, 0.54))
		var interior_asset := _instantiate_world_asset(home_interior_assets[i], home)
		if interior_asset != null:
			interior_asset.name = "Home_Interior_" + character_names[i]
			legacy_bed.visible = false
			legacy_table.visible = false
			legacy_table_top.visible = false
			_add_home_furniture_collision(home, i)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 2.8, 0)
		lamp.light_color = Color(1.0, 0.78, 0.52) if i != 1 else Color(0.70, 0.82, 1.0)
		lamp.light_energy = 0.55
		lamp.omni_range = 8.0
		lamp.visible = false
		home.add_child(lamp)
		home_interior_lights.append(lamp)
		var sign := Label3D.new()
		sign.text = character_home_names[i]
		sign.position = Vector3(0, 4.2, -4.6)
		sign.font_size = 30
		sign.modulate = Color(1.0, 0.88, 0.55)
		home.add_child(sign)
		var marker_mesh := CylinderMesh.new()
		marker_mesh.top_radius = 1.5
		marker_mesh.bottom_radius = 1.5
		marker_mesh.height = 0.06
		var marker := MeshInstance3D.new()
		marker.mesh = marker_mesh
		marker.position = Vector3(0, 0.04, -7.0)
		marker.material_override = _mat(Color(0.12, 0.78, 0.55, 0.65))
		home.add_child(marker)


func _add_home_furniture_collision(home: Node3D, home_index: int) -> void:
	# Low-cost invisible proxies keep the detailed imported furniture physically solid.
	var collision_records: Array[Dictionary] = []
	if home_index == 0:
		collision_records = [
			{"size": Vector3(2.8, 1.0, 3.2), "position": Vector3(-2.0, 0.55, 1.25)},
			{"size": Vector3(1.25, 2.4, 1.65), "position": Vector3(3.55, 1.2, 2.05)}
		]
	elif home_index == 1:
		collision_records = [
			{"size": Vector3(3.7, 1.5, 1.3), "position": Vector3(-1.9, 0.8, 1.55)},
			{"size": Vector3(2.2, 1.8, 0.8), "position": Vector3(2.7, 0.9, -2.75)}
		]
	else:
		collision_records = [
			{"size": Vector3(2.7, 1.0, 1.7), "position": Vector3(-1.3, 0.55, 0.75)},
			{"size": Vector3(1.5, 1.3, 4.2), "position": Vector3(3.05, 0.65, 1.3)}
		]
	for record in collision_records:
		var furniture_body := StaticBody3D.new()
		furniture_body.name = "Interior_Furniture_Collision"
		furniture_body.add_to_group("home_interior_furniture_collision")
		furniture_body.position = record["position"]
		home.add_child(furniture_body)
		var furniture_shape := CollisionShape3D.new()
		var furniture_box := BoxShape3D.new()
		furniture_box.size = record["size"]
		furniture_shape.shape = furniture_box
		furniture_body.add_child(furniture_shape)


func _build_city_streetlight(world_position: Vector3) -> void:
	var lamp := Node3D.new()
	lamp.position = world_position
	add_child(lamp)
	var authored_streetlight := _instantiate_world_asset("Dhaka_Streetlight", lamp)
	if authored_streetlight == null:
		if city_streetlight_pole_mesh == null:
			city_streetlight_pole_mesh = CylinderMesh.new()
			city_streetlight_pole_mesh.top_radius = 0.07
			city_streetlight_pole_mesh.bottom_radius = 0.11
			city_streetlight_pole_mesh.height = 5.2
		var pole := MeshInstance3D.new()
		pole.mesh = city_streetlight_pole_mesh
		pole.position.y = 2.6
		pole.material_override = _city_material(Color(0.16, 0.18, 0.20))
		lamp.add_child(pole)
		_city_box(lamp, Vector3(0.95, 0.16, 0.42), Vector3(0.34, 5.12, 0.0), Color(0.90, 0.82, 0.56))
	var street_light := OmniLight3D.new()
	street_light.name = "NightStreetLamp"
	street_light.position = Vector3(0.34, 4.95, 0.0)
	street_light.light_color = Color(1.0, 0.78, 0.48)
	street_light.light_energy = 0.72
	street_light.omni_range = 11.0
	street_light.shadow_enabled = false
	street_light.visible = false
	lamp.add_child(street_light)
	city_street_lights.append(street_light)


func _build_emergency_response_system() -> void:
	emergency_response_system = EmergencyResponseManager.new()
	emergency_response_system.name = "Dhaka_Emergency_Response_System"
	add_child(emergency_response_system)
	emergency_response_system.connect("unit_arrived", Callable(self, "_on_emergency_unit_arrived"))


func _on_emergency_unit_arrived(pedestrian_name: String, incident_state: String) -> void:
	for pedestrian_index in range(pedestrians.size()):
		var pedestrian: Dictionary = pedestrians[pedestrian_index]
		if String(pedestrian.get("name", "")) != pedestrian_name:
			continue
		if incident_state == "fatal":
			pedestrian["routine_state"] = "emergency team completed response"
			pedestrian["injury_timer"] = minf(float(pedestrian.get("injury_timer", 45.0)), 18.0)
		else:
			pedestrian["injury_state"] = "assisted"
			pedestrian["injury_timer"] = 5.0
			pedestrian["routine_state"] = "receiving medical assistance"
			var body := pedestrian["body"] as CharacterBody3D
			body.visible = true
			var shapes: Array = body.find_children("*", "CollisionShape3D", true, false)
			if not shapes.is_empty():
				(shapes[0] as CollisionShape3D).set_deferred("disabled", false)
		return


func _build_pedestrians() -> void:
	# Lightweight ambient pedestrians establish everyday city life on the sidewalks.
	var pedestrian_specs: Array[Dictionary] = [
		{"name": "Rafi", "dialogue": ["Morning! The roads get busy after sunset.", "The corner shop sells water if you run out.", "Fuel and repairs are available at the three roadside service bays.", "Keep an eye on your stamina when sprinting."], "position": Vector3(-9.5, 0.0, -34.0), "axis": Vector3(0.0, 0.0, 1.0), "min": -43.0, "max": -19.0, "speed": 1.15, "jacket": Color(0.16, 0.38, 0.68), "pants": Color(0.12, 0.14, 0.18)},
		{"name": "Nila", "dialogue": ["I like walking this avenue before the traffic builds.", "You can save your progress when you rest at home.", "Try switching characters to see their own homes.", "Traffic moves faster during the morning and evening rush."], "position": Vector3(9.5, 0.0, 34.0), "axis": Vector3(0.0, 0.0, -1.0), "min": 19.0, "max": 43.0, "speed": 1.05, "jacket": Color(0.62, 0.25, 0.16), "pants": Color(0.18, 0.19, 0.22)},
		{"name": "Imran", "dialogue": ["That red car looks quick. The garage lets you change its paint.", "Metallic paint and alloy rims are in the garage panel.", "Drive carefully around moving traffic.", "The garage offers engine power and fuel economy upgrades."], "position": Vector3(-34.0, 0.0, 9.5), "axis": Vector3(1.0, 0.0, 0.0), "min": -43.0, "max": -19.0, "speed": 1.0, "jacket": Color(0.18, 0.48, 0.32), "pants": Color(0.14, 0.16, 0.19)},
		{"name": "Sadia", "dialogue": ["The city clock keeps moving, even while you explore.", "Streetlights and home lights turn on after dark.", "You can skip between day and night from the pause menu.", "City traffic slows down at night and speeds up during rush hour."], "position": Vector3(34.0, 0.0, -9.5), "axis": Vector3(-1.0, 0.0, 0.0), "min": 19.0, "max": 43.0, "speed": 1.2, "jacket": Color(0.58, 0.48, 0.20), "pants": Color(0.15, 0.17, 0.20)},
		{"name": "Kamal", "dialogue": ["Each character has a separate personal story.", "Look for the active mission marker to find your next destination.", "Finish a story task to earn cash for your character.", "Your mission HUD now shows the distance to the active waypoint."], "position": Vector3(-57.5, 0.0, -34.0), "axis": Vector3(0.0, 0.0, 1.0), "min": -43.0, "max": -19.0, "speed": 0.95, "jacket": Color(0.48, 0.24, 0.50), "pants": Color(0.13, 0.15, 0.18)},
		{"name": "Tania", "dialogue": ["Need a break? Head home and use REST / SAVE.", "Your home position and wallet are saved separately.", "The phone has contacts for optional cheat codes.", "Service bills combine fuel refill and vehicle repair costs."], "position": Vector3(57.5, 0.0, 34.0), "axis": Vector3(0.0, 0.0, -1.0), "min": 19.0, "max": 43.0, "speed": 1.1, "jacket": Color(0.20, 0.46, 0.54), "pants": Color(0.16, 0.16, 0.17)},
		{"name": "Ayan", "dialogue": ["I wait for the WALK signal before crossing.", "The traffic lights give us a safe crossing window.", "Please stop behind the white line."], "position": Vector3(-8.6, 0.0, -9.0), "axis": Vector3(0.0, 0.0, 0.0), "min": -8.6, "max": 8.6, "speed": 0.0, "jacket": Color(0.12, 0.42, 0.72), "pants": Color(0.12, 0.14, 0.18), "crossing": true, "crossing_direction": 1.0},
		{"name": "Mira", "dialogue": ["The WALK light is on. Let's cross safely.", "The junction gives pedestrians their own signal phase.", "Drivers should wait while people cross."], "position": Vector3(8.6, 0.0, 9.0), "axis": Vector3(0.0, 0.0, 0.0), "min": -8.6, "max": 8.6, "speed": 0.0, "jacket": Color(0.72, 0.30, 0.42), "pants": Color(0.16, 0.16, 0.20), "crossing": true, "crossing_direction": -1.0}
	]
	for spec in pedestrian_specs:
		var pedestrian := CharacterBody3D.new()
		pedestrian.name = "City_Pedestrian"
		pedestrian.position = spec["position"]
		var collision := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.28
		capsule.height = 1.75
		collision.shape = capsule
		collision.position.y = 0.88
		pedestrian.add_child(collision)
		add_child(pedestrian)
		pedestrian.set_meta("pedestrian_actor", true)
		var pedestrian_model := _load_pedestrian_model(pedestrians.size())
		var pedestrian_animator: AnimationPlayer
		var left_leg: MeshInstance3D
		var right_leg: MeshInstance3D
		if pedestrian_model != null:
			pedestrian_model.name = "Pedestrian_Model_" + String(spec["name"])
			pedestrian_model.position = Vector3.ZERO
			pedestrian_model.scale = Vector3(0.78, 0.78, 0.78)
			_apply_character_palette(pedestrian_model, spec["jacket"], spec["pants"])
			pedestrian.add_child(pedestrian_model)
			var pedestrian_animators := pedestrian_model.find_children("*", "AnimationPlayer", true, false)
			if not pedestrian_animators.is_empty():
				pedestrian_animator = pedestrian_animators[0] as AnimationPlayer
				var walk_clip := ""
				for clip_name in pedestrian_animator.get_animation_list():
					if String(clip_name).to_lower().contains("walk"):
						walk_clip = String(clip_name)
						break
				if not walk_clip.is_empty():
					pedestrian_animator.play(walk_clip)
			# Hidden compatibility pivots keep the existing patrol gait code safe on fallback assets.
			left_leg = MeshInstance3D.new()
			left_leg.mesh = CapsuleMesh.new()
			left_leg.visible = false
			pedestrian.add_child(left_leg)
			right_leg = MeshInstance3D.new()
			right_leg.mesh = CapsuleMesh.new()
			right_leg.visible = false
			pedestrian.add_child(right_leg)
		else:
			_character_capsule(pedestrian, 0.25, 0.82, Vector3(0.0, 1.18, 0.0), spec["jacket"])
			_character_sphere(pedestrian, 0.18, Vector3(0.0, 1.76, 0.0), Color(0.72, 0.55, 0.40))
			left_leg = _character_capsule(pedestrian, 0.115, 0.72, Vector3(-0.13, 0.48, 0.0), spec["pants"])
			right_leg = _character_capsule(pedestrian, 0.115, 0.72, Vector3(0.13, 0.48, 0.0), spec["pants"])
			_character_capsule(pedestrian, 0.09, 0.62, Vector3(-0.31, 1.18, 0.0), spec["jacket"])
			_character_capsule(pedestrian, 0.09, 0.62, Vector3(0.31, 1.18, 0.0), spec["jacket"])
		pedestrians.append({
			"body": pedestrian,
			"model": pedestrian_model,
			"animator": pedestrian_animator,
			"name": spec["name"],
			"dialogue": spec["dialogue"],
			"dialogue_index": pedestrian_dialogue_counts[pedestrians.size()],
			"axis": spec["axis"],
			"patrol_axis": spec["axis"],
			"min": spec["min"],
			"max": spec["max"],
			"speed": spec["speed"],
			"personality": ["friendly", "curious", "cautious", "confident", "helpful", "shy", "cautious", "helpful"][pedestrians.size()],
			"role": ["student", "shop assistant", "mechanic", "commuter", "delivery worker", "resident", "crossing pedestrian", "crossing pedestrian"][pedestrians.size()],
			"relationship": pedestrian_relationships[pedestrians.size()],
			"crossing": bool(spec.get("crossing", false)),
			"crossing_direction": float(spec.get("crossing_direction", 0.0)),
			"crossing_started": false,
			"crossing_complete": false,
			"alert_timer": 0.0,
			"last_player_event": "",
			"routine_state": "commuting",
			"injury_state": "",
			"injury_timer": 0.0,
			"fatal_visibility_timer": 0.0,
			"spawn_position": spec["position"],
			"emergency_requested": false,
			"left_leg": left_leg,
			"right_leg": right_leg
		})


func _set_pedestrian_animation(pedestrian: Dictionary, moving: bool) -> void:
	var animator := pedestrian.get("animator") as AnimationPlayer
	if animator == null:
		return
	var desired_clip := "Walk_Cycle" if moving else "Idle_Breathing"
	for clip_name in animator.get_animation_list():
		if String(clip_name) == desired_clip:
			if animator.current_animation != desired_clip:
				animator.play(desired_clip)
			return


func _handle_pedestrian_impact(pedestrian_body: CharacterBody3D, relative_velocity: Vector3) -> void:
	for pedestrian_index in range(pedestrians.size()):
		var pedestrian: Dictionary = pedestrians[pedestrian_index]
		if pedestrian.get("body") != pedestrian_body:
			continue
		if not String(pedestrian.get("injury_state", "")).is_empty():
			return
		var impact: Dictionary = pedestrian_damage_model.evaluate(relative_velocity)
		if impact.is_empty():
			return
		var injury_state := String(impact["state"])
		pedestrian["injury_state"] = injury_state
		pedestrian["injury_timer"] = float(impact["recovery_time"])
		pedestrian["fatal_visibility_timer"] = 1.5 if bool(impact.get("fatal", false)) else 0.0
		pedestrian["routine_state"] = injury_state
		pedestrian["axis"] = Vector3.ZERO
		pedestrian_body.velocity = Vector3.ZERO
		var pedestrian_collisions: Array = pedestrian_body.find_children("*", "CollisionShape3D", true, false)
		var pedestrian_collision := pedestrian_collisions[0] as CollisionShape3D if not pedestrian_collisions.is_empty() else null
		if bool(impact.get("fatal", false)) and pedestrian_collision != null:
			pedestrian_collision.set_deferred("disabled", true)
		pedestrian["alert_timer"] = 0.0
		if bool(impact["emergency_required"]) and not bool(pedestrian.get("emergency_requested", false)):
			pedestrian["emergency_requested"] = true
			if emergency_response_events.size() >= 16:
				emergency_response_events.pop_front()
			emergency_response_events.append({
				"type": "pedestrian_injury",
				"name": String(pedestrian.get("name", "Pedestrian")),
				"position": pedestrian_body.global_position,
				"severity": float(impact["severity"]),
				"state": injury_state
			})
		if bool(impact.get("fatal", false)):
			status_label.text = "WASTED  •  Fatal pedestrian incident recorded"
		else:
			status_label.text = "PEDESTRIAN DOWN  •  Emergency response requested" if bool(impact["emergency_required"]) else "PEDESTRIAN STARTLED  •  Slow down"
		return


func _move_pedestrians(delta: float) -> void:
	var walk_time := float(Time.get_ticks_msec()) * 0.001
	var is_night := time_of_day < 0.22 or time_of_day >= 0.78
	# Routine decisions run once per second; movement stays lightweight for 3 GB devices.
	npc_ai_refresh += delta
	if npc_ai_refresh >= 1.0:
		npc_ai_refresh = 0.0
		for npc in pedestrians:
			var hour := time_of_day * 24.0
			if hour >= 22.0 or hour < 5.0:
				npc["routine_state"] = "heading home"
			elif hour >= 7.0 and hour < 10.0:
				npc["routine_state"] = "morning commute"
			elif hour >= 16.0 and hour < 19.0:
				npc["routine_state"] = "evening rush"
			else:
				npc["routine_state"] = "daily errands"
	var pedestrian_pace := 0.72 if is_night else 1.0
	if (time_of_day >= 0.28 and time_of_day <= 0.38) or (time_of_day >= 0.66 and time_of_day <= 0.76):
		pedestrian_pace = 1.12
	for pedestrian_index in range(pedestrians.size()):
		var pedestrian: Dictionary = pedestrians[pedestrian_index]
		var body := pedestrian["body"] as CharacterBody3D
		var injury_state := String(pedestrian.get("injury_state", ""))
		if not injury_state.is_empty():
			pedestrian["injury_timer"] = maxf(0.0, float(pedestrian.get("injury_timer", 0.0)) - delta)
			if injury_state == "fatal":
				pedestrian["fatal_visibility_timer"] = maxf(0.0, float(pedestrian.get("fatal_visibility_timer", 0.0)) - delta)
				if float(pedestrian["fatal_visibility_timer"]) <= 0.0:
					body.visible = false
				if float(pedestrian["injury_timer"]) <= 0.0:
					pedestrian["injury_state"] = ""
					pedestrian["emergency_requested"] = false
					pedestrian["routine_state"] = "returned after emergency response"
					pedestrian["fatal_visibility_timer"] = 0.0
					body.global_position = pedestrian.get("spawn_position", body.global_position)
					body.visible = true
					var respawn_collisions: Array = body.find_children("*", "CollisionShape3D", true, false)
					var respawn_collision := respawn_collisions[0] as CollisionShape3D if not respawn_collisions.is_empty() else null
					if respawn_collision != null:
						respawn_collision.set_deferred("disabled", false)
				injury_state = String(pedestrian.get("injury_state", ""))
			elif float(pedestrian["injury_timer"]) <= 0.0:
				match injury_state:
					"unconscious":
						pedestrian["injury_state"] = "seriously_injured"
						pedestrian["injury_timer"] = 20.0
					"seriously_injured":
						pedestrian["injury_state"] = "injured"
						pedestrian["injury_timer"] = 12.0
					"injured":
						pedestrian["injury_state"] = "assisted"
						pedestrian["injury_timer"] = 4.0
					_:
						pedestrian["injury_state"] = ""
						pedestrian["emergency_requested"] = false
						pedestrian["routine_state"] = "recovering"
				injury_state = String(pedestrian.get("injury_state", ""))
			if not injury_state.is_empty():
				pedestrian["routine_state"] = injury_state
				pedestrian["axis"] = Vector3.ZERO
				body.velocity = Vector3.ZERO
				body.move_and_slide()
				continue
		var axis: Vector3 = pedestrian["axis"]
		if bool(pedestrian.get("crossing", false)):
			if traffic_light_phase != 4:
				pedestrian["crossing_started"] = false
				pedestrian["crossing_complete"] = false
				pedestrian["routine_state"] = "waiting at crossing"
				axis = Vector3.ZERO
			elif not bool(pedestrian["crossing_complete"]):
				pedestrian["crossing_started"] = true
				pedestrian["routine_state"] = "crossing safely"
				axis = Vector3(float(pedestrian["crossing_direction"]), 0.0, 0.0)
			else:
				pedestrian["routine_state"] = "crossing complete"
			axis = axis.normalized()
			pedestrian["axis"] = axis
			body.velocity = axis * 3.0
			if axis.length_squared() > 0.01:
				var crossing_yaw := atan2(-axis.x, -axis.z)
				body.rotation.y = lerp_angle(body.rotation.y, crossing_yaw, minf(1.0, delta * 7.0))
			# Crossing is constrained to a reserved zebra-marking lane; scripted motion avoids curb/body jitter.
			body.position.x += axis.x * 3.0 * delta
			if axis.x > 0.0 and body.position.x >= 8.6:
				body.position.x = 8.6
				pedestrian["crossing_complete"] = true
				pedestrian["routine_state"] = "crossed safely"
				pedestrian["crossing_direction"] = -1.0
				axis = Vector3.ZERO
			elif axis.x < 0.0 and body.position.x <= -8.6:
				body.position.x = -8.6
				pedestrian["crossing_complete"] = true
				pedestrian["routine_state"] = "crossed safely"
				pedestrian["crossing_direction"] = 1.0
				axis = Vector3.ZERO
			if bool(pedestrian["crossing_complete"]):
				body.velocity = Vector3.ZERO
			pedestrian["axis"] = axis
			_set_pedestrian_animation(pedestrian, axis.length_squared() > 0.01)
			var crossing_phase := sin(walk_time * 15.0) * 0.42 if axis.length_squared() > 0.01 else 0.0
			(pedestrian["left_leg"] as MeshInstance3D).rotation.x = crossing_phase
			(pedestrian["right_leg"] as MeshInstance3D).rotation.x = -crossing_phase
			continue
		# Patrol bounds apply only to the fixed patrol lane, never to temporary avoidance directions.
		if float(pedestrian["alert_timer"]) <= 0.0:
			axis = pedestrian["patrol_axis"]
			var coordinate := body.position.x if absf(axis.x) > 0.5 else body.position.z
			if coordinate >= float(pedestrian["max"]):
				if absf(axis.x) > 0.5:
					body.position.x = float(pedestrian["max"])
				else:
					body.position.z = float(pedestrian["max"])
				axis = -axis
			elif coordinate <= float(pedestrian["min"]):
				if absf(axis.x) > 0.5:
					body.position.x = float(pedestrian["min"])
				else:
					body.position.z = float(pedestrian["min"])
				axis = -axis
			pedestrian["patrol_axis"] = axis
		pedestrian["axis"] = axis
		var walk_speed := float(pedestrian["speed"]) * pedestrian_pace
		# Nearby pedestrians step aside from an approaching car; horn reactions are remembered separately.
		var alert_timer := maxf(0.0, float(pedestrian["alert_timer"]) - delta)
		var vehicle_distance := body.global_position.distance_to(car.global_position) if driving else INF
		if horn_pressed and driving and alert_timer <= delta and vehicle_distance < 14.0:
			var escape_direction := body.global_position - car.global_position
			escape_direction.y = 0.0
			if escape_direction.length_squared() > 0.01:
				axis = escape_direction.normalized()
				pedestrian["axis"] = axis
				alert_timer = 1.8
				pedestrian["routine_state"] = "startled"
				pedestrian["last_player_event"] = "horn"
				pedestrian_relationships[pedestrian_index] = maxi(0, pedestrian_relationships[pedestrian_index] - 3)
				pedestrian["relationship"] = pedestrian_relationships[pedestrian_index]
		elif driving and vehicle_distance < 4.5 and alert_timer <= delta:
			var yield_direction := body.global_position - car.global_position
			yield_direction.y = 0.0
			if yield_direction.length_squared() > 0.01:
				axis = yield_direction.normalized()
				pedestrian["axis"] = axis
				alert_timer = 1.2
				pedestrian["routine_state"] = "yielding to traffic"
		if alert_timer > 0.0:
			walk_speed *= 2.0
		elif String(pedestrian["routine_state"]) == "heading home":
			walk_speed *= 0.72
		pedestrian["alert_timer"] = alert_timer
		var traffic_avoidance: Vector3 = body.get_meta("traffic_avoidance_vector", Vector3.ZERO)
		traffic_avoidance.y = 0.0
		if alert_timer <= 0.0 and traffic_avoidance.length_squared() > 0.01:
			axis = (axis + traffic_avoidance.normalized() * 0.85).normalized()
			pedestrian["axis"] = axis
		body.velocity = axis * walk_speed
		if axis.length_squared() > 0.01:
			var facing_yaw := atan2(-axis.x, -axis.z)
			body.rotation.y = lerp_angle(body.rotation.y, facing_yaw, minf(1.0, delta * 7.0))
		body.move_and_slide()
		_set_pedestrian_animation(pedestrian, axis.length_squared() > 0.01)
		var phase := sin(walk_time * walk_speed * 5.0) * 0.42
		(pedestrian["left_leg"] as MeshInstance3D).rotation.x = phase
		(pedestrian["right_leg"] as MeshInstance3D).rotation.x = -phase


func _character_capsule(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	part.material_override = _mat(color)
	parent.add_child(part)
	return part

func _character_sphere(parent: Node3D, radius: float, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	part.material_override = _mat(color)
	parent.add_child(part)
	return part

func _tag_character_outfit_part(part: MeshInstance3D, category: String) -> void:
	part.set_meta("outfit_category", category)



func _update_character_idle_poses(delta: float) -> void:
	character_idle_clock += delta
	for index in range(character_visuals.size()):
		var hero := character_visuals[index]
		if hero == null or not hero.visible:
			continue
		var base_position: Vector3 = hero.get_meta("idle_base_position", hero.position)
		var base_rotation: Vector3 = hero.get_meta("idle_base_rotation", hero.rotation)
		if driving:
			hero.position = base_position
			hero.rotation = base_rotation
			continue
		# A restrained breathing sway keeps fallback visuals alive; imported
		# rigged GLBs also play their own Idle_Breathing animation clip.
		var phase := character_idle_clock * 1.6 + float(index) * 2.1
		hero.position = base_position + Vector3(0.0, sin(phase) * 0.012, 0.0)
		hero.rotation = base_rotation + Vector3(0.0, sin(phase * 0.55) * 0.018, sin(phase * 0.8) * 0.006)



func _update_character_animation_state(delta: float) -> void:
	if driving or not is_instance_valid(player):
		character_animation_refresh = 0.0
		return
	character_animation_refresh += delta
	if character_animation_refresh < 0.12:
		return
	character_animation_refresh = fposmod(character_animation_refresh, 0.12)
	var horizontal_speed := Vector2(player.velocity.x, player.velocity.z).length()
	var wanted_clip := "Idle"
	if horizontal_speed > 0.25:
		wanted_clip = "Run" if run_pressed and stamina > 0.0 else "Walk"
	for hero in character_visuals:
		if hero == null or not hero.visible or not bool(hero.get_meta("production_character_glb", false)):
			continue
		var animation_players := hero.find_children("*", "AnimationPlayer", true, false)
		for animation_player_node in animation_players:
			var animation_player := animation_player_node as AnimationPlayer
			var chosen_clip := ""
			for clip_name in animation_player.get_animation_list():
				if String(clip_name).to_lower().contains(wanted_clip.to_lower()):
					chosen_clip = clip_name
					break
			if chosen_clip.is_empty() and wanted_clip != "Idle_Breathing":
				for clip_name in animation_player.get_animation_list():
					if String(clip_name).to_lower().contains("idle"):
						chosen_clip = clip_name
						break
			if not chosen_clip.is_empty() and animation_player.current_animation != chosen_clip:
				animation_player.play(chosen_clip)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = character_world_positions[character_index]
	add_child(player)

	# Three distinct, original in-engine character meshes. These are lightweight
	# procedural visual models; collision remains a separate capsule and no
	# Rockstar geometry, textures, scans or clothing are used.
	for index in range(3):
		var hero := _load_protagonist_model(index)
		if hero == null:
			hero = _build_original_hero_visual(index)
		hero.name = ["Marcus_Original_Model", "Felix_Original_Model", "Damian_Original_Model"][index]
		hero.set_meta("idle_base_position", hero.position)
		hero.set_meta("idle_base_rotation", hero.rotation)
		hero.visible = index == character_index
		player.add_child(hero)
		character_visuals.append(hero)

	var collision := CollisionShape3D.new()
	var capsule_shape := CapsuleShape3D.new()
	capsule_shape.radius = 0.32
	capsule_shape.height = 1.9
	collision.shape = capsule_shape
	player.add_child(collision)


func _build_protagonist_life_director() -> void:
	var director_script := load("res://Scripts/ProtagonistLifeDirector.gd") as Script
	if director_script == null:
		push_warning("Protagonist life director script is unavailable; inactive protagonists will remain at their saved positions.")
		return
	protagonist_life_director = director_script.new()
	protagonist_life_director.name = "Protagonist_Life_Director"
	add_child(protagonist_life_director)
	protagonist_life_director.call("initialize", character_index, character_world_positions, character_home_positions, character_visuals, player)


func _load_protagonist_model(index: int) -> Node3D:
	var names := ["Marcus", "Felix", "Damian"]
	var model_path := "res://Assets/Characters/%s_Original.glb" % names[index]
	if not ResourceLoader.exists(model_path):
		return null
	var packed_model := load(model_path) as PackedScene
	if packed_model == null:
		push_warning("Could not load protagonist GLB: " + model_path)
		return null
	var imported_model := packed_model.instantiate() as Node3D
	if imported_model == null:
		push_warning("Protagonist GLB root is not a Node3D: " + model_path)
		return null
	imported_model.name = names[index] + "_Original_Model"
	# Blender source models are grounded at y=0; player origin is at standing height.
	imported_model.position = Vector3(0.0, -1.0, 0.0)
	imported_model.set_meta("production_character_glb", true)
	var animation_players := imported_model.find_children("*", "AnimationPlayer", true, false)
	for animation_player_node in animation_players:
		var animation_player := animation_player_node as AnimationPlayer
		var clips := animation_player.get_animation_list()
		var idle_clip := ""
		for clip_name in clips:
			var clip := animation_player.get_animation(clip_name)
			if clip != null:
				clip.loop_mode = Animation.LOOP_LINEAR
			if String(clip_name).to_lower().contains("idle"):
				idle_clip = clip_name
		if not idle_clip.is_empty():
			animation_player.play(idle_clip)
		elif not clips.is_empty():
			animation_player.play(clips[0])
	return imported_model


func _load_pedestrian_model(index: int) -> Node3D:
	var names := ["Rafi", "Nila", "Imran", "Sadia", "Kamal", "Tania", "Ayan", "Mira"]
	if index < 0 or index >= names.size():
		return null
	var model_path := "res://Assets/Characters/%s_Original.glb" % names[index]
	if not ResourceLoader.exists(model_path):
		return null
	var packed_model := load(model_path) as PackedScene
	if packed_model == null:
		push_warning("Could not load pedestrian GLB: " + model_path)
		return null
	var imported_model := packed_model.instantiate() as Node3D
	if imported_model == null:
		push_warning("Pedestrian GLB root is not a Node3D: " + model_path)
		return null
	imported_model.name = names[index] + "_NPC_Original_Model"
	imported_model.position = Vector3.ZERO
	imported_model.set_meta("production_character_glb", true)
	imported_model.set_meta("production_pedestrian_glb", true)
	var animation_players := imported_model.find_children("*", "AnimationPlayer", true, false)
	for animation_player_node in animation_players:
		var animation_player := animation_player_node as AnimationPlayer
		var clips := animation_player.get_animation_list()
		var walk_clip := ""
		for clip_name in clips:
			var clip := animation_player.get_animation(clip_name)
			if clip != null:
				clip.loop_mode = Animation.LOOP_LINEAR
			if String(clip_name).to_lower().contains("walk"):
				walk_clip = clip_name
		if not walk_clip.is_empty():
			animation_player.play(walk_clip)
		elif not clips.is_empty():
			animation_player.play(clips[0])
	return imported_model


func _build_original_hero_visual(index: int) -> Node3D:
	var root := Node3D.new()
	var names := ["Marcus_Original_Model", "Felix_Original_Model", "Damian_Original_Model"]
	root.name = names[index]

	var skin_tones := [Color(0.66, 0.43, 0.30), Color(0.48, 0.31, 0.23), Color(0.70, 0.50, 0.37)]
	var hair_colors := [Color(0.035, 0.028, 0.024), Color(0.018, 0.014, 0.012), Color(0.055, 0.043, 0.032)]
	var jacket_colors := [Color(0.035, 0.045, 0.06), Color(0.10, 0.20, 0.34), Color(0.16, 0.20, 0.12)]
	var shirt_colors := [Color(0.82, 0.83, 0.80), Color(0.88, 0.88, 0.84), Color(0.34, 0.35, 0.32)]
	var pants_colors := [Color(0.075, 0.08, 0.09), Color(0.055, 0.065, 0.08), Color(0.10, 0.105, 0.095)]
	var shoe_colors := [Color(0.045, 0.045, 0.05), Color(0.12, 0.13, 0.15), Color(0.08, 0.075, 0.065)]
	var skin: Color = skin_tones[index]
	var hair: Color = hair_colors[index]
	var jacket: Color = jacket_colors[index]
	var shirt: Color = shirt_colors[index]
	var pants: Color = pants_colors[index]
	var shoes: Color = shoe_colors[index]

	# Distinct silhouettes: Marcus broad/solid, Felix lean/athletic,
	# Damian wiry with a slightly longer face and 33-year-old appearance.
	var shoulder_width: float = [0.70, 0.62, 0.64][index]
	var torso_height: float = [0.72, 0.68, 0.70][index]
	var leg_spread: float = [0.17, 0.145, 0.155][index]
	var head_width: float = [0.245, 0.215, 0.225][index]
	var head_height: float = [0.275, 0.29, 0.30][index]
	var body_depth: float = [0.36, 0.32, 0.33][index]

	# Trousers, articulated-looking knees and footwear.
	_tag_character_outfit_part(_character_capsule(root, 0.135, 0.78, Vector3(-leg_spread, -0.55, 0.0), pants), "pants")
	_tag_character_outfit_part(_character_capsule(root, 0.135, 0.78, Vector3(leg_spread, -0.55, 0.0), pants), "pants")
	_box(root, Vector3(0.25, 0.13, 0.40), Vector3(-leg_spread, -0.96, -0.075), shoes)
	_box(root, Vector3(0.25, 0.13, 0.40), Vector3(leg_spread, -0.96, -0.075), shoes)
	_box(root, Vector3(0.29, 0.055, 0.035), Vector3(-leg_spread, -0.43, -0.142), Color(0.16, 0.16, 0.17))
	_box(root, Vector3(0.29, 0.055, 0.035), Vector3(leg_spread, -0.43, -0.142), Color(0.16, 0.16, 0.17))

	# Layered upper body and separate shirt panel for future outfit swapping.
	_tag_character_outfit_part(_box(root, Vector3(shoulder_width, torso_height, body_depth), Vector3(0.0, 0.25, 0.0), jacket), "jacket")
	_tag_character_outfit_part(_box(root, Vector3(0.25, 0.55, 0.025), Vector3(0.0, 0.25, -body_depth * 0.51), shirt), "shirt")
	_tag_character_outfit_part(_box(root, Vector3(0.075, 0.46, 0.035), Vector3(-0.16, 0.27, -body_depth * 0.56), jacket.lightened(0.10)), "jacket")
	_tag_character_outfit_part(_box(root, Vector3(0.075, 0.46, 0.035), Vector3(0.16, 0.27, -body_depth * 0.56), jacket.lightened(0.10)), "jacket")
	_box(root, Vector3(0.20, 0.035, 0.025), Vector3(0.0, 0.04, -body_depth * 0.54), Color(0.58, 0.48, 0.30))

	# Arms, wrists and hands.
	_tag_character_outfit_part(_character_capsule(root, 0.105, 0.68, Vector3(-shoulder_width * 0.63, 0.22, 0.0), jacket), "jacket")
	_tag_character_outfit_part(_character_capsule(root, 0.105, 0.68, Vector3(shoulder_width * 0.63, 0.22, 0.0), jacket), "jacket")
	_character_sphere(root, 0.105, Vector3(-shoulder_width * 0.63, -0.18, -0.005), skin)
	_character_sphere(root, 0.105, Vector3(shoulder_width * 0.63, -0.18, -0.005), skin)
	_character_capsule(root, 0.085, 0.20, Vector3(0.0, 0.68, 0.0), skin)

	# Original head proportions and facial landmarks. Front faces toward -Z.
	var head := _character_sphere(root, 0.225, Vector3(0.0, 0.98, -0.012), skin)
	head.scale = Vector3(head_width / 0.225, head_height / 0.225, 0.90)
	_character_sphere(root, 0.055, Vector3(-head_width * 0.94, 0.99, -0.005), skin)
	_character_sphere(root, 0.055, Vector3(head_width * 0.94, 0.99, -0.005), skin)
	_character_sphere(root, 0.027, Vector3(-0.082, 1.015, -0.205), Color(0.92, 0.79, 0.65))
	_character_sphere(root, 0.027, Vector3(0.082, 1.015, -0.205), Color(0.92, 0.79, 0.65))
	_character_sphere(root, 0.015, Vector3(-0.082, 1.015, -0.226), Color(0.12, 0.075, 0.045))
	_character_sphere(root, 0.015, Vector3(0.082, 1.015, -0.226), Color(0.12, 0.075, 0.045))
	_box(root, Vector3(0.095, 0.026, 0.035), Vector3(-0.082, 1.065, -0.205), hair)
	_box(root, Vector3(0.095, 0.026, 0.035), Vector3(0.082, 1.065, -0.205), hair)
	_character_sphere(root, 0.034, Vector3(0.0, 0.965, -0.235), skin)
	_box(root, Vector3(0.105, 0.018, 0.018), Vector3(0.0, 0.895, -0.218), Color(0.22, 0.10, 0.085))

	# Hair silhouettes are intentionally different and remain separate meshes.
	var hair_cap := _character_sphere(root, 0.228, Vector3(0.0, 1.115, 0.012), hair)
	if index == 0:
		hair_cap.scale = Vector3(1.02, 0.48, 0.96)
		_box(root, Vector3(0.43, 0.075, 0.22), Vector3(0.0, 1.145, -0.015), hair)
		_character_sphere(root, 0.105, Vector3(0.0, 0.865, -0.19), Color(0.20, 0.14, 0.11))
	elif index == 1:
		hair_cap.scale = Vector3(0.98, 0.42, 0.90)
		_character_sphere(root, 0.075, Vector3(-0.17, 1.075, 0.005), hair)
		_character_sphere(root, 0.075, Vector3(0.17, 1.075, 0.005), hair)
	else:
		hair_cap.scale = Vector3(1.05, 0.60, 1.02)
		_character_sphere(root, 0.095, Vector3(-0.19, 1.055, 0.015), hair)
		_character_sphere(root, 0.095, Vector3(0.19, 1.055, 0.015), hair)
		_character_sphere(root, 0.075, Vector3(0.0, 1.105, 0.13), hair)

	# Facial hair distinguishes the adult leads without resembling any existing game face.
	if index == 0:
		_character_sphere(root, 0.13, Vector3(0.0, 0.855, -0.16), Color(0.16, 0.12, 0.095))
	elif index == 2:
		_character_sphere(root, 0.12, Vector3(0.0, 0.86, -0.16), Color(0.19, 0.14, 0.11))
		_box(root, Vector3(0.06, 0.018, 0.02), Vector3(0.0, 0.91, -0.23), Color(0.19, 0.14, 0.11))

	# Added anatomical shaping: jaw, cheek planes, nose bridge, ears and neck.
	var jaw := _character_sphere(root, 0.145, Vector3(0.0, 0.875, -0.115), skin)
	jaw.name = "Face_Jaw_Structure"
	jaw.scale = Vector3(0.88, 0.62, 0.72)
	for side in [-1.0, 1.0]:
		var cheek := _character_sphere(root, 0.075, Vector3(side * head_width * 0.62, 0.94, -0.175), skin)
		cheek.name = "Face_Cheek_Plane"
		cheek.scale = Vector3(1.0, 0.72, 0.62)
		var ear_inner := _character_sphere(root, 0.026, Vector3(side * head_width * 1.08, 0.99, -0.045), Color(0.38, 0.19, 0.15))
		ear_inner.name = "Face_Ear_Detail"
	var nose_bridge := _character_capsule(root, 0.022, 0.105, Vector3(0.0, 0.995, -0.225), skin)
	nose_bridge.name = "Face_Nose_Bridge"
	# Neck and layered collar connect the head to the upper body more naturally.
	var neck := _character_capsule(root, 0.095, 0.23, Vector3(0.0, 0.69, 0.0), skin)
	neck.name = "Anatomical_Neck"
	for side in [-1.0, 1.0]:
		var collar := _box(root, Vector3(0.13, 0.16, 0.055), Vector3(side * 0.095, 0.57, -0.17), shirt)
		collar.name = "Shirt_Collar_Panel"
		var cuff := _character_sphere(root, 0.11, Vector3(side * shoulder_width * 0.63, -0.12, 0.0), jacket.lightened(0.08))
		cuff.name = "Jacket_Cuff"
	# Small seam and sole layers add readable clothing construction.
	for side in [-1.0, 1.0]:
		var shoe_sole := _box(root, Vector3(0.255, 0.035, 0.405), Vector3(side * leg_spread, -1.025, -0.075), Color(0.018, 0.02, 0.023))
		shoe_sole.name = "Shoe_Rubber_Sole"
		var trouser_seam := _box(root, Vector3(0.018, 0.42, 0.018), Vector3(side * leg_spread, -0.55, -0.139), pants.lightened(0.10))
		trouser_seam.name = "Trouser_Stitch_Line"

	# Face readability and garment construction detail pass.
	_add_protagonist_detail_pass(root, index, skin, hair, jacket, shirt, pants, shoes, shoulder_width, leg_spread, body_depth)
	# Small, swappable identity accessories; no permanent branded graphics.
	if index == 0:
		_box(root, Vector3(0.12, 0.025, 0.025), Vector3(0.0, 0.51, -0.19), Color(0.62, 0.55, 0.38))
	elif index == 1:
		_character_sphere(root, 0.025, Vector3(0.0, 0.54, -0.19), Color(0.72, 0.72, 0.68))
	else:
		_box(root, Vector3(0.018, 0.20, 0.025), Vector3(0.24, 0.24, -0.17), Color(0.30, 0.31, 0.27))

	return root



func _add_protagonist_detail_pass(root: Node3D, index: int, skin: Color, hair: Color, jacket: Color, shirt: Color, pants: Color, shoes: Color, shoulder_width: float, leg_spread: float, body_depth: float) -> void:
	# Layered eyes, brows and lips provide stronger facial read at gameplay distance.
	var iris_colors := [Color(0.20, 0.11, 0.065), Color(0.12, 0.19, 0.16), Color(0.30, 0.20, 0.11)]
	for side in [-1.0, 1.0]:
		var iris := _character_sphere(root, 0.016, Vector3(side * 0.082, 1.015, -0.231), iris_colors[index])
		iris.name = "Face_Iris"
		iris.scale = Vector3(1.0, 0.95, 0.52)
		var pupil := _character_sphere(root, 0.008, Vector3(side * 0.082, 1.015, -0.239), Color(0.012, 0.01, 0.009))
		pupil.name = "Face_Pupil"
		var lower_lid := _character_sphere(root, 0.032, Vector3(side * 0.082, 0.986, -0.207), skin.darkened(0.10))
		lower_lid.name = "Face_Lower_Eyelid"
		lower_lid.scale = Vector3(1.0, 0.24, 0.40)
		var brow := _box(root, Vector3(0.12, 0.035, 0.035), Vector3(side * 0.082, 1.067, -0.203), hair)
		brow.name = "Face_Brow_Ridge"
		brow.rotation.z = side * (0.045 if index == 0 else 0.10 if index == 1 else -0.06)
		var ear_lobe := _character_sphere(root, 0.035, Vector3(side * 0.255, 0.925, -0.035), skin)
		ear_lobe.name = "Face_Ear_Lobe"
	# Nose wings and a subtle lower lip add shape without high-cost geometry.
	for side in [-1.0, 1.0]:
		var nostril_wing := _character_sphere(root, 0.026, Vector3(side * 0.027, 0.955, -0.235), skin)
		nostril_wing.name = "Face_Nostril_Wing"
	var lower_lip := _box(root, Vector3(0.075, 0.012, 0.016), Vector3(0.0, 0.884, -0.229), Color(0.38, 0.18, 0.15))
	lower_lip.name = "Face_Lower_Lip"
	# Individual fingers and thumbs make hands less like featureless spheres.
	for side in [-1.0, 1.0]:
		var hand_x: float = side * shoulder_width * 0.63
		for finger_index in range(4):
			var finger_x: float = hand_x + (float(finger_index) - 1.5) * 0.043
			var finger := _character_capsule(root, 0.022, 0.105, Vector3(finger_x, -0.285, -0.025), skin)
			finger.name = "Hand_Finger_%d" % finger_index
		var thumb := _character_capsule(root, 0.026, 0.105, Vector3(hand_x + side * 0.095, -0.225, -0.045), skin)
		thumb.name = "Hand_Thumb"
		thumb.rotation.z = -side * 0.72
	# Jacket pocket flaps, central closure and shirt buttons are wardrobe parts.
	for side in [-1.0, 1.0]:
		var pocket := _box(root, Vector3(0.18, 0.13, 0.025), Vector3(side * shoulder_width * 0.27, 0.36, -body_depth * 0.54), jacket.darkened(0.12))
		pocket.name = "Jacket_Chest_Pocket"
		_tag_character_outfit_part(pocket, "jacket")
		var pocket_flap := _box(root, Vector3(0.19, 0.035, 0.03), Vector3(side * shoulder_width * 0.27, 0.425, -body_depth * 0.56), jacket.lightened(0.08))
		pocket_flap.name = "Jacket_Pocket_Flap"
		_tag_character_outfit_part(pocket_flap, "jacket")
	for button_index in range(3):
		var button := _character_sphere(root, 0.014, Vector3(0.0, 0.42 - float(button_index) * 0.14, -body_depth * 0.57), Color(0.68, 0.62, 0.48))
		button.name = "Shirt_Button"
	# Stitching, laces and toe caps make the lower outfit less block-like.
	for side in [-1.0, 1.0]:
		for lace_index in range(3):
			var lace := _box(root, Vector3(0.12, 0.012, 0.018), Vector3(side * leg_spread, -0.925 + float(lace_index) * 0.035, -0.245), Color(0.62, 0.62, 0.59))
			lace.name = "Shoe_Lace"
		var toe_cap := _character_sphere(root, 0.11, Vector3(side * leg_spread, -0.955, -0.235), shoes.lightened(0.10))
		toe_cap.name = "Shoe_Toe_Cap"
	# Small character-specific details: Marcus' watch, Felix' wrist band, Damian's worn cuff.
	if index == 0:
		var watch := _box(root, Vector3(0.075, 0.055, 0.08), Vector3(-shoulder_width * 0.63, -0.12, -0.09), Color(0.68, 0.56, 0.28))
		watch.name = "Marcus_Wristwatch"
	elif index == 1:
		var wristband := _character_sphere(root, 0.09, Vector3(shoulder_width * 0.63, -0.15, 0.0), Color(0.035, 0.04, 0.045))
		wristband.name = "Felix_Wrist_Band"
	else:
		var cuff_patch := _box(root, Vector3(0.12, 0.08, 0.035), Vector3(-shoulder_width * 0.63, -0.12, -0.095), Color(0.24, 0.25, 0.20))
		cuff_patch.name = "Damian_Worn_Cuff_Patch"


func _apply_character_palette(root: Node3D, jacket_color: Color, pants_color: Color) -> void:
	if bool(root.get_meta("production_character_glb", false)):
		for imported_part in root.find_children("*", "MeshInstance3D", true, false):
			var imported_mesh := imported_part as MeshInstance3D
			var imported_name := String(imported_mesh.name)
			if imported_name.begins_with("Jacket_"):
				imported_mesh.material_override = _mat(jacket_color)
			elif imported_name.begins_with("Pants_"):
				imported_mesh.material_override = _mat(pants_color)
		return
	var base_jacket := Color(0.035, 0.045, 0.06)
	var base_pants := Color(0.025, 0.03, 0.04)
	for part in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_part := part as MeshInstance3D
		var old_material := mesh_part.material_override as StandardMaterial3D
		if old_material == null:
			continue
		if old_material.albedo_color.is_equal_approx(base_jacket):
			mesh_part.material_override = _mat(jacket_color)
		elif old_material.albedo_color.is_equal_approx(base_pants):
			mesh_part.material_override = _mat(pants_color)

func _build_car() -> void:
	vehicle_damage_part_nodes.clear()
	car = CharacterBody3D.new()
	car.name = "Velocity"
	car.position = Vector3(0, 0.53, 5)
	add_child(car)
	car_paint = _beveled_vehicle_body(car, Vector3(2.0, 0.7, 3.8), Vector3.ZERO, 0.12)
	_box(car, Vector3(1.55, 0.65, 1.7), Vector3(0, 0.62, -0.25), Color(0.12, 0.22, 0.30))
	sport_spoiler = Node3D.new()
	sport_spoiler.name = "RearSpoiler"
	car.add_child(sport_spoiler)
	_box(sport_spoiler, Vector3(1.9, 0.10, 0.34), Vector3(0, 0.66, 1.72), Color(0.06, 0.07, 0.09))
	for spoiler_x in [-0.68, 0.68]:
		_box(sport_spoiler, Vector3(0.08, 0.34, 0.08), Vector3(spoiler_x, 0.48, 1.62), Color(0.08, 0.09, 0.11))
	for x in [-1.02, 1.02]:
		for z in [-1.2, 1.2]:
			var wheel_pivot := Node3D.new()
			wheel_pivot.position = Vector3(x, -0.25, z)
			car.add_child(wheel_pivot)
			var tire := MeshInstance3D.new()
			var tire_mesh := CylinderMesh.new()
			tire_mesh.top_radius = 0.36
			tire_mesh.bottom_radius = 0.36
			tire_mesh.height = 0.24
			tire.mesh = tire_mesh
			tire.rotation.z = PI / 2.0
			tire.material_override = _mat(Color(0.025, 0.028, 0.032))
			wheel_pivot.add_child(tire)
			var sport_rim := _make_rim(wheel_pivot, signf(x), 0.0)
			sport_rims.append(sport_rim)
			sport_wheel_pivots.append(wheel_pivot)
	_make_vehicle_lights(car)
	_add_car_detail_package(car, false)
	_add_premium_vehicle_details(car, false)
	_add_vehicle_form_details(car, false)
	_add_vehicle_interior_details(car, false)
	var car_collision := CollisionShape3D.new()
	var car_shape := BoxShape3D.new()
	car_shape.size = Vector3(1.85, 0.8, 3.55)
	car_collision.shape = car_shape
	car.add_child(car_collision)
	suv_visual = Node3D.new()
	suv_visual.name = "MetroSUV"
	car.add_child(suv_visual)
	suv_paint = _beveled_vehicle_body(suv_visual, Vector3(2.0, 0.95, 3.8), Vector3(0, 0.12, 0), 0.14)
	_box(suv_visual, Vector3(1.7, 0.82, 2.15), Vector3(0, 0.92, -0.15), Color(0.10, 0.20, 0.28))
	for x in [-1.02, 1.02]:
		for z in [-1.2, 1.2]:
			var wheel_pivot := Node3D.new()
			wheel_pivot.position = Vector3(x, -0.25, z)
			suv_visual.add_child(wheel_pivot)
			var tire := MeshInstance3D.new()
			var tire_mesh := CylinderMesh.new()
			tire_mesh.top_radius = 0.36
			tire_mesh.bottom_radius = 0.36
			tire_mesh.height = 0.24
			tire.mesh = tire_mesh
			tire.rotation.z = PI / 2.0
			tire.material_override = _mat(Color(0.025, 0.028, 0.032))
			wheel_pivot.add_child(tire)
			var suv_rim := _make_rim(wheel_pivot, signf(x), 0.0)
			suv_rims.append(suv_rim)
			suv_wheel_pivots.append(wheel_pivot)
	_make_vehicle_lights(suv_visual)
	_add_car_detail_package(suv_visual, true)
	_add_premium_vehicle_details(suv_visual, true)
	_add_vehicle_form_details(suv_visual, true)
	_add_vehicle_interior_details(suv_visual, true)
	_add_performance_wheel_details(suv_wheel_pivots)
	_add_performance_wheel_details(sport_wheel_pivots)
	# Use the authored, optimized SUV body while retaining the existing animated wheel pivots.
	suv_model = _instantiate_world_asset("Traffic_SUV", car, Vector3(0.0, -0.23, 0.0))
	if is_instance_valid(suv_model):
		suv_model.name = "Player_Authored_SUV"
		for suv_child in suv_visual.get_children():
			if suv_child not in suv_wheel_pivots:
				suv_child.visible = false
			_apply_imported_suv_paint()
	_build_player_vehicle_door()
	suv_visual.visible = selected_suv
	if is_instance_valid(suv_model):
		suv_model.visible = selected_suv
	car_paint.visible = not selected_suv
	_refresh_car_paint()
	for rim in sport_rims + suv_rims:
		var rim_material := _mat(rim_colors[rim_index])
		rim_material.metallic = 0.82
		rim_material.roughness = 0.24
		rim.material_override = rim_material
	sport_spoiler.visible = spoiler_enabled
	# Replace the procedural sport-car visuals only when the detailed GLB is bundled.
	var sport_model_candidates := [
		"res://Assets/DhakaVelocity_Super3D_SportSedan_Optimized.glb",
		"res://Assets/DhakaVelocity_Super3D_SportSedan.glb",
		"res://Assets/DhakaVelocity_Super3D_SportSedan(1).glb"
	]
	var sport_model_path := ""
	for candidate_path in sport_model_candidates:
		if ResourceLoader.exists(candidate_path):
			sport_model_path = candidate_path
			break
	if not sport_model_path.is_empty():
		var sport_scene := load(sport_model_path) as PackedScene
		if sport_scene != null:
			sport_model = sport_scene.instantiate() as Node3D
			sport_model.name = "Super3DSportSedan"
			car.add_child(sport_model)
			# The supplied model is 2.39 x 1.39 x 4.46 m with its tyres at y=0.
			# Scale it to the prototype chassis and align the tyre bottoms with ground.
			sport_model.scale = Vector3.ONE
			sport_model.position = Vector3(0.0, -0.53, 0.05)
			car_shape.size = Vector3(1.95, 0.8, 4.3)
			_prepare_imported_sedan_wheels(sport_model)
			_setup_imported_sedan_lighting(sport_model)
			_setup_imported_sedan_cabin(sport_model)
			sport_model.visible = not selected_suv
			_cache_imported_vehicle_damage_parts(sport_model)
			# Keep the physics collider and alternate SUV; hide only old sport-car visuals.
			for old_visual in car.get_children():
				if old_visual == sport_model or old_visual == suv_visual or old_visual == vehicle_door_pivot or old_visual is CollisionShape3D or String(old_visual.name).begins_with("Passenger_Door_"):
					continue
				if old_visual is Node3D:
					old_visual.visible = false
			_remove_procedural_sedan_light_refs()
		else:
			push_warning("Detailed sport car GLB could not be instantiated; using procedural visuals.")
	else:
		push_warning("Detailed sport car GLB is not bundled yet; using procedural visuals.")
	if is_instance_valid(sport_model):
		_apply_imported_sedan_paint()
	_build_vehicle_damage_visuals()
	_apply_selected_vehicle_visual()


func _build_motorcycle_visual() -> void:
	bike_visual = Node3D.new()
	bike_visual.name = "Dhaka_Street_Motorcycle"
	car.add_child(bike_visual)
	var chrome := _mat(Color(0.58, 0.64, 0.68))
	var rubber := _mat(Color(0.018, 0.022, 0.026))
	var red := Color(0.78, 0.08, 0.055)
	for wheel_z in [-1.02, 1.02]:
		var pivot := Node3D.new()
		pivot.name = "Motorcycle_Front_Wheel" if wheel_z < 0.0 else "Motorcycle_Rear_Wheel"
		pivot.position = Vector3(0.0, -0.17, wheel_z)
		bike_visual.add_child(pivot)
		var tire := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.34
		tm.bottom_radius = 0.34
		tm.height = 0.16
		tire.mesh = tm
		tire.rotation.z = PI * 0.5
		tire.material_override = rubber
		pivot.add_child(tire)
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.12
		hm.bottom_radius = 0.12
		hm.height = 0.19
		hub.mesh = hm
		hub.rotation.z = PI * 0.5
		hub.material_override = chrome
		pivot.add_child(hub)
		bike_wheel_pivots.append(pivot)
	_box(bike_visual, Vector3(0.16, 0.16, 1.30), Vector3(0.0, 0.04, 0.05), Color(0.12, 0.16, 0.20))
	_box(bike_visual, Vector3(0.58, 0.38, 0.62), Vector3(0.0, 0.48, -0.28), red)
	_box(bike_visual, Vector3(0.42, 0.14, 0.58), Vector3(0.0, 0.66, 0.34), Color(0.055, 0.06, 0.07))
	_box(bike_visual, Vector3(0.48, 0.42, 0.42), Vector3(0.0, -0.02, 0.08), Color(0.22, 0.24, 0.26))
	_box(bike_visual, Vector3(0.12, 0.12, 0.72), Vector3(0.0, -0.10, 0.70), chrome.albedo_color)
	for side in [-1.0, 1.0]:
		var fork := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.045
		fm.bottom_radius = 0.055
		fm.height = 0.86
		fork.mesh = fm
		fork.position = Vector3(side * 0.10, 0.02, -0.82)
		fork.rotation.x = -0.18
		fork.material_override = chrome
		bike_visual.add_child(fork)
	_box(bike_visual, Vector3(0.86, 0.07, 0.10), Vector3(0.0, 0.73, -0.78), chrome.albedo_color)
	var bike_headlamp := _box(bike_visual, Vector3(0.24, 0.22, 0.12), Vector3(0.0, 0.52, -1.00), Color(1.0, 0.84, 0.52))
	var bike_headlamp_material := _mat(Color(1.0, 0.84, 0.52))
	bike_headlamp_material.emission_enabled = true
	bike_headlamp_material.emission = Color(1.0, 0.78, 0.42)
	bike_headlamp_material.emission_energy_multiplier = 0.7 if headlights_enabled else 0.0
	bike_headlamp.material_override = bike_headlamp_material
	headlamp_meshes.append(bike_headlamp)
	var bike_spot := SpotLight3D.new()
	bike_spot.name = "Motorcycle_Headlight_Beam"
	bike_spot.position = Vector3(0.0, 0.53, -1.05)
	bike_spot.rotation.x = -0.12
	bike_spot.spot_range = 28.0
	bike_spot.spot_angle = 34.0
	bike_spot.light_energy = 1.8
	bike_spot.visible = headlights_enabled
	bike_visual.add_child(bike_spot)
	headlight_nodes.append(bike_spot)
	_box(bike_visual, Vector3(0.12, 0.12, 0.18), Vector3(0.0, 0.20, 1.02), Color(0.85, 0.06, 0.035))
	var bike_brake := _box(bike_visual, Vector3(0.22, 0.12, 0.08), Vector3(0.0, 0.38, 0.96), Color(0.75, 0.035, 0.025))
	var bike_brake_material := _mat(Color(0.75, 0.035, 0.025))
	bike_brake_material.emission_enabled = true
	bike_brake_material.emission = Color(1.0, 0.025, 0.01)
	bike_brake_material.emission_energy_multiplier = 0.35
	bike_brake.material_override = bike_brake_material
	brake_lamps.append(bike_brake)
	for side in [-1.0, 1.0]:
		for z_pos in [-0.88, 0.92]:
			var indicator := _box(bike_visual, Vector3(0.10, 0.09, 0.10), Vector3(side * 0.34, 0.43, z_pos), Color(1.0, 0.48, 0.06))
			var indicator_material := _mat(Color(1.0, 0.48, 0.06))
			indicator_material.emission_enabled = true
			indicator_material.emission = Color(1.0, 0.35, 0.025)
			indicator_material.emission_energy_multiplier = 0.0
			indicator.material_override = indicator_material
			turn_signal_lamps.append(indicator)
	var rider := Node3D.new()
	rider.name = "Motorcycle_Rider"
	bike_visual.add_child(rider)
	_box(rider, Vector3(0.48, 0.66, 0.30), Vector3(0.0, 0.98, 0.12), Color(0.10, 0.16, 0.24))
	_box(rider, Vector3(0.34, 0.34, 0.34), Vector3(0.0, 1.48, -0.12), Color(0.045, 0.055, 0.065))
	_box(rider, Vector3(0.36, 0.10, 0.12), Vector3(0.0, 1.43, -0.30), Color(0.30, 0.72, 0.82))
	for side in [-1.0, 1.0]:
		_box(rider, Vector3(0.14, 0.52, 0.14), Vector3(side * 0.29, 0.90, -0.30), Color(0.12, 0.17, 0.23))
		_box(rider, Vector3(0.14, 0.56, 0.15), Vector3(side * 0.15, 0.34, 0.38), Color(0.055, 0.065, 0.08))
	bike_visual.visible = false


func _apply_selected_vehicle_visual() -> void:
	if not is_instance_valid(bike_visual):
		return
	bike_visual.visible = bike_selected
	for child in car.get_children():
		if child == bike_visual or child is CollisionShape3D:
			continue
		if child is Node3D:
			child.visible = not bike_selected
	if not bike_selected:
		suv_visual.visible = selected_suv
		if is_instance_valid(suv_model):
			suv_model.visible = selected_suv
		car_paint.visible = not selected_suv
		if is_instance_valid(sport_model):
			sport_model.visible = not selected_suv
	for child in car.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D:
			(child.shape as BoxShape3D).size = Vector3(0.92, 0.92, 2.55) if bike_selected else (Vector3(1.95, 0.8, 4.3) if is_instance_valid(sport_model) else Vector3(1.85, 0.8, 3.55))
	if enter_exit_button:
		enter_exit_button.text = ("DISMOUNT" if driving else "RIDE") if bike_selected else ("EXIT" if driving else "ENTER")


func _build_vehicle_damage_visuals() -> void:
	if is_instance_valid(vehicle_damage_visual_root):
		vehicle_damage_visual_root.queue_free()
	vehicle_damage_visual_root = Node3D.new()
	vehicle_damage_visual_root.name = "Vehicle_Damage_Presentation"
	car.add_child(vehicle_damage_visual_root)
	vehicle_damage_marks.clear()
	var scratch_material := _mat(Color(0.075, 0.065, 0.055))
	scratch_material.roughness = 0.94
	var bright_scratch_material := _mat(Color(0.38, 0.36, 0.32))
	bright_scratch_material.roughness = 0.88
	var zone_layout := {
		"front": [Vector3(0.0, 0.08, -2.015), Vector3(0.0, 0.0, 0.0)],
		"rear": [Vector3(0.0, 0.08, 2.015), Vector3(0.0, 0.0, 0.0)],
		"left_side": [Vector3(-1.015, 0.12, 0.0), Vector3(0.0, 0.0, 0.0)],
		"right_side": [Vector3(1.015, 0.12, 0.0), Vector3(0.0, 0.0, 0.0)],
		"front_left": [Vector3(-0.92, 0.12, -1.48), Vector3(0.0, 0.0, 0.0)],
		"front_right": [Vector3(0.92, 0.12, -1.48), Vector3(0.0, 0.0, 0.0)],
		"rear_left": [Vector3(-0.92, 0.12, 1.48), Vector3(0.0, 0.0, 0.0)],
		"rear_right": [Vector3(0.92, 0.12, 1.48), Vector3(0.0, 0.0, 0.0)],
		"roof": [Vector3(0.0, 1.08, 0.0), Vector3(0.0, 0.0, 0.0)],
		"underbody": [Vector3(0.0, -0.335, 0.0), Vector3(0.0, 0.0, 0.0)]
	}
	for zone_variant in zone_layout.keys():
		var zone := String(zone_variant)
		var mark_group := Node3D.new()
		mark_group.name = "Damage_" + zone
		vehicle_damage_visual_root.add_child(mark_group)
		var anchor: Vector3 = zone_layout[zone][0]
		for mark_index in range(3):
			var mark_size := Vector3(0.018, 0.012, 0.34)
			var mark_position := anchor
			if zone == "front" or zone == "rear":
				mark_size = Vector3(0.34, 0.018, 0.014)
				mark_position.x += float(mark_index - 1) * 0.24
			elif zone == "roof" or zone == "underbody":
				mark_size = Vector3(0.32, 0.014, 0.018)
				mark_position.z += float(mark_index - 1) * 0.28
			else:
				mark_position.z += float(mark_index - 1) * 0.28
				mark_position.y += float(mark_index) * 0.035
			var mark := _box(mark_group, mark_size, mark_position, Color(0.075, 0.065, 0.055) if mark_index != 1 else Color(0.38, 0.36, 0.32))
			mark.name = "Scrape_Mark_%d" % mark_index
			mark.material_override = scratch_material if mark_index != 1 else bright_scratch_material
			mark.visible = false
		vehicle_damage_marks[zone] = mark_group

	# Recessed, localized dent panels sit just above the body surface. The center
	# of each patch is pushed inward; its scale follows the saved deformation value.
	vehicle_damage_dent_nodes.clear()
	var dent_material := _mat(Color(0.12, 0.14, 0.16))
	dent_material.metallic = 0.42
	dent_material.roughness = 0.72
	var dent_crease_material := _mat(Color(0.28, 0.30, 0.32))
	dent_crease_material.metallic = 0.58
	dent_crease_material.roughness = 0.56
	var dent_layout := {
		"front": [Vector3(0.0, 0.08, -2.015), Vector3(0.0, PI, 0.0), Vector3(0.0, 0.0, -1.0), Vector2(0.62, 0.30)],
		"rear": [Vector3(0.0, 0.08, 2.015), Vector3.ZERO, Vector3(0.0, 0.0, 1.0), Vector2(0.62, 0.30)],
		"left_side": [Vector3(-1.015, 0.12, 0.0), Vector3(0.0, -PI * 0.5, 0.0), Vector3(-1.0, 0.0, 0.0), Vector2(0.54, 0.28)],
		"right_side": [Vector3(1.015, 0.12, 0.0), Vector3(0.0, PI * 0.5, 0.0), Vector3(1.0, 0.0, 0.0), Vector2(0.54, 0.28)],
		"front_left": [Vector3(-0.92, 0.12, -1.48), Vector3(0.0, -PI * 0.5, 0.0), Vector3(-1.0, 0.0, 0.0), Vector2(0.40, 0.24)],
		"front_right": [Vector3(0.92, 0.12, -1.48), Vector3(0.0, PI * 0.5, 0.0), Vector3(1.0, 0.0, 0.0), Vector2(0.40, 0.24)],
		"rear_left": [Vector3(-0.92, 0.12, 1.48), Vector3(0.0, -PI * 0.5, 0.0), Vector3(-1.0, 0.0, 0.0), Vector2(0.40, 0.24)],
		"rear_right": [Vector3(0.92, 0.12, 1.48), Vector3(0.0, PI * 0.5, 0.0), Vector3(1.0, 0.0, 0.0), Vector2(0.40, 0.24)],
		"roof": [Vector3(0.0, 1.08, 0.0), Vector3(-PI * 0.5, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector2(0.58, 0.34)],
		"underbody": [Vector3(0.0, -0.335, 0.0), Vector3(PI * 0.5, 0.0, 0.0), Vector3(0.0, -1.0, 0.0), Vector2(0.48, 0.26)]
	}
	for zone_variant in dent_layout.keys():
		var zone := String(zone_variant)
		var dent_data: Array = dent_layout[zone]
		var dent := MeshInstance3D.new()
		dent.name = "Damage_Dent_" + zone
		dent.mesh = _build_vehicle_dent_patch_mesh()
		dent.material_override = dent_material
		dent.position = dent_data[0] + dent_data[2] * 0.018
		dent.rotation = dent_data[1]
		dent.scale = Vector3(float(dent_data[3].x), float(dent_data[3].y), 1.0)
		dent.visible = false
		vehicle_damage_visual_root.add_child(dent)
		var crease_mesh := BoxMesh.new()
		crease_mesh.size = Vector3(0.72, 0.018, 0.012)
		for crease_side in [-1.0, 1.0]:
			var crease := MeshInstance3D.new()
			crease.name = "Fold_Crease"
			crease.mesh = crease_mesh
			crease.material_override = dent_crease_material
			crease.position = Vector3(0.0, crease_side * 0.16, 0.006)
			dent.add_child(crease)
		vehicle_damage_dent_nodes[zone] = dent
	_build_vehicle_wreck_effects()
	_update_vehicle_damage_visuals()


func _build_vehicle_wreck_effects() -> void:
	wreck_effect_root = Node3D.new()
	wreck_effect_root.name = "Vehicle_Wreck_Effects"
	car.add_child(wreck_effect_root)
	_build_collision_feedback_emitters()
	wreck_fire_light = OmniLight3D.new()
	wreck_fire_light.name = "Wreck_Fire_Glow"
	wreck_fire_light.position = Vector3(0.0, 0.55, 0.0)
	wreck_fire_light.light_color = Color(1.0, 0.24, 0.035)
	wreck_fire_light.light_energy = 2.2
	wreck_fire_light.omni_range = 5.0
	wreck_fire_light.visible = false
	wreck_effect_root.add_child(wreck_fire_light)
	var fire_material := ParticleProcessMaterial.new()
	fire_material.direction = Vector3(0.0, 1.0, 0.0)
	fire_material.spread = 28.0
	fire_material.gravity = Vector3(0.0, 1.8, 0.0)
	fire_material.initial_velocity_min = 0.45
	fire_material.initial_velocity_max = 1.6
	fire_material.scale_min = 0.08
	fire_material.scale_max = 0.22
	fire_material.color = Color(1.0, 0.25, 0.035, 0.72)
	var fire_mesh := SphereMesh.new()
	fire_mesh.radius = 0.075
	fire_mesh.height = 0.15
	var fire_mesh_material := _mat(Color(1.0, 0.22, 0.025))
	fire_mesh_material.emission_enabled = true
	fire_mesh_material.emission = Color(1.0, 0.16, 0.015)
	fire_mesh_material.emission_energy_multiplier = 2.0
	fire_mesh.material = fire_mesh_material
	wreck_fire_particles = GPUParticles3D.new()
	wreck_fire_particles.name = "Wreck_Fire_Particles"
	wreck_fire_particles.position = Vector3(0.0, 0.32, 0.0)
	wreck_fire_particles.amount = 18
	wreck_fire_particles.lifetime = 1.1
	wreck_fire_particles.emitting = false
	wreck_fire_particles.process_material = fire_material
	wreck_fire_particles.draw_pass_1 = fire_mesh
	wreck_effect_root.add_child(wreck_fire_particles)
	var blast_material := ParticleProcessMaterial.new()
	blast_material.direction = Vector3(0.0, 1.0, 0.0)
	blast_material.spread = 180.0
	blast_material.gravity = Vector3(0.0, -4.0, 0.0)
	blast_material.initial_velocity_min = 3.0
	blast_material.initial_velocity_max = 8.0
	blast_material.scale_min = 0.06
	blast_material.scale_max = 0.18
	blast_material.color = Color(1.0, 0.48, 0.08, 0.9)
	var blast_mesh := SphereMesh.new()
	blast_mesh.radius = 0.07
	blast_mesh.height = 0.14
	blast_mesh.material = fire_mesh_material
	wreck_blast_particles = GPUParticles3D.new()
	wreck_blast_particles.name = "Wreck_Blast_Burst"
	wreck_blast_particles.position = Vector3(0.0, 0.35, 0.0)
	wreck_blast_particles.amount = 32
	wreck_blast_particles.lifetime = 0.72
	wreck_blast_particles.one_shot = true
	wreck_blast_particles.explosiveness = 1.0
	wreck_blast_particles.emitting = false
	wreck_blast_particles.process_material = blast_material
	wreck_blast_particles.draw_pass_1 = blast_mesh
	wreck_effect_root.add_child(wreck_blast_particles)


func _build_collision_feedback_emitters() -> void:
	var spark_material := ParticleProcessMaterial.new()
	spark_material.direction = Vector3(0.0, 0.25, 1.0)
	spark_material.spread = 42.0
	spark_material.gravity = Vector3(0.0, -9.0, 0.0)
	spark_material.initial_velocity_min = 3.0
	spark_material.initial_velocity_max = 7.5
	spark_material.scale_min = 0.018
	spark_material.scale_max = 0.045
	spark_material.color = Color(1.0, 0.62, 0.16, 1.0)
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.025
	spark_mesh.height = 0.05
	var spark_material_visual := _mat(Color(1.0, 0.55, 0.12))
	spark_material_visual.emission_enabled = true
	spark_material_visual.emission = Color(1.0, 0.36, 0.06)
	spark_material_visual.emission_energy_multiplier = 3.0
	spark_mesh.material = spark_material_visual
	collision_spark_particles = GPUParticles3D.new()
	collision_spark_particles.name = "Collision_Sparks"
	collision_spark_particles.amount = 28
	collision_spark_particles.lifetime = 0.38
	collision_spark_particles.one_shot = true
	collision_spark_particles.explosiveness = 1.0
	collision_spark_particles.emitting = false
	collision_spark_particles.process_material = spark_material
	collision_spark_particles.draw_pass_1 = spark_mesh
	wreck_effect_root.add_child(collision_spark_particles)

	var debris_material := ParticleProcessMaterial.new()
	debris_material.direction = Vector3(0.0, 0.35, 1.0)
	debris_material.spread = 68.0
	debris_material.gravity = Vector3(0.0, -7.0, 0.0)
	debris_material.initial_velocity_min = 1.0
	debris_material.initial_velocity_max = 3.4
	debris_material.scale_min = 0.025
	debris_material.scale_max = 0.075
	debris_material.color = Color(0.28, 0.72, 0.88, 0.82)
	var debris_mesh := BoxMesh.new()
	debris_mesh.size = Vector3(0.035, 0.012, 0.055)
	debris_mesh.material = _mat(Color(0.24, 0.64, 0.82))
	collision_debris_particles = GPUParticles3D.new()
	collision_debris_particles.name = "Collision_Glass_Debris"
	collision_debris_particles.amount = 18
	collision_debris_particles.lifetime = 0.8
	collision_debris_particles.one_shot = true
	collision_debris_particles.explosiveness = 1.0
	collision_debris_particles.emitting = false
	collision_debris_particles.process_material = debris_material
	collision_debris_particles.draw_pass_1 = debris_mesh
	wreck_effect_root.add_child(collision_debris_particles)


func _spawn_vehicle_collision_feedback(local_contact: Vector3, local_normal: Vector3, impact: Dictionary) -> void:
	if not is_instance_valid(wreck_effect_root):
		return
	var severity := clampf(float(impact.get("severity", 0.0)), 0.0, 1.0)
	if severity < 0.12:
		return
	if is_instance_valid(collision_spark_particles):
		collision_spark_particles.position = local_contact
		var spark_process := collision_spark_particles.process_material as ParticleProcessMaterial
		if spark_process != null:
			spark_process.direction = local_normal.normalized() if local_normal.length() > 0.1 else Vector3.UP
		collision_spark_particles.amount = clampi(8 + int(severity * 28.0), 8, 36)
		collision_spark_particles.restart()
		collision_spark_particles.emitting = true
	var debris_count := int(impact.get("debris_count", 0))
	if debris_count > 0 and is_instance_valid(collision_debris_particles):
		collision_debris_particles.position = local_contact
		collision_debris_particles.amount = clampi(debris_count * 2, 4, 18)
		collision_debris_particles.restart()
		collision_debris_particles.emitting = true


func _update_vehicle_damage_visuals() -> void:
	for part_variant in vehicle_damage_part_nodes.keys():
		var part_key := String(part_variant)
		var health := float(vehicle_damage_model.part_health.get(part_key, 100.0))
		var part_nodes: Array = vehicle_damage_part_nodes[part_key]
		for part_node_variant in part_nodes:
			var part_node := part_node_variant as Node3D
			if is_instance_valid(part_node):
				part_node.visible = health > 0.0
	for zone_variant in vehicle_damage_marks.keys():
		var zone := String(zone_variant)
		var group := vehicle_damage_marks[zone] as Node3D
		if group == null:
			continue
		var health := float(vehicle_damage_model.component_health.get(zone, 100.0))
		for mark_index in range(group.get_child_count()):
			var mark := group.get_child(mark_index) as MeshInstance3D
			if mark != null:
				mark.visible = health <= [88.0, 65.0, 38.0][mark_index]
	_refresh_vehicle_dent_visuals()
	if is_instance_valid(sport_model):
		var front_health := minf(
			float(vehicle_damage_model.component_health.get("front", 100.0)),
			minf(float(vehicle_damage_model.component_health.get("front_left", 100.0)), float(vehicle_damage_model.component_health.get("front_right", 100.0)))
		)
		for lamp_node in sport_model.find_children("LED headlamp*", "MeshInstance3D", true, false):
			(lamp_node as MeshInstance3D).visible = front_health > 18.0


func _build_vehicle_dent_patch_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid_size := 7
	var vertices := PackedVector3Array()
	for y_index in range(grid_size):
		for x_index in range(grid_size):
			var u := float(x_index) / float(grid_size - 1)
			var v := float(y_index) / float(grid_size - 1)
			var depression := -0.075 * sin(PI * u) * sin(PI * v)
			vertices.append(Vector3(u - 0.5, v - 0.5, depression))
	for y_index in range(grid_size - 1):
		for x_index in range(grid_size - 1):
			var index := y_index * grid_size + x_index
			surface.add_vertex(vertices[index])
			surface.add_vertex(vertices[index + 1])
			surface.add_vertex(vertices[index + grid_size + 1])
			surface.add_vertex(vertices[index])
			surface.add_vertex(vertices[index + grid_size + 1])
			surface.add_vertex(vertices[index + grid_size])
	surface.generate_normals()
	return surface.commit()


func _refresh_vehicle_dent_visuals() -> void:
	for zone_variant in vehicle_damage_dent_nodes.keys():
		var zone := String(zone_variant)
		var dent := vehicle_damage_dent_nodes[zone] as MeshInstance3D
		if not is_instance_valid(dent):
			continue
		var deformation := clampf(float(vehicle_damage_model.panel_deformation.get(zone, 0.0)), 0.0, 1.0)
		dent.visible = deformation >= 0.08
		var base_size := Vector2(0.40, 0.22)
		if zone == "front" or zone == "rear":
			base_size = Vector2(0.62, 0.30)
		elif zone == "left_side" or zone == "right_side":
			base_size = Vector2(0.54, 0.28)
		elif zone == "roof":
			base_size = Vector2(0.58, 0.34)
		elif zone == "underbody":
			base_size = Vector2(0.48, 0.26)
		var strength := 0.70 + deformation * 0.90
		dent.scale = Vector3(base_size.x * strength, base_size.y * strength, 1.0)


func _trigger_vehicle_wreck_presentation(blast_eligible: bool) -> void:
	if wreck_presentation_started:
		return
	wreck_presentation_started = true
	if is_instance_valid(wreck_fire_light):
		wreck_fire_light.visible = true
	if is_instance_valid(wreck_fire_particles):
		wreck_fire_particles.emitting = true
	if blast_eligible and is_instance_valid(wreck_blast_particles):
		wreck_blast_particles.restart()
		wreck_blast_particles.emitting = true
	if engine_audio and engine_audio.playing:
		engine_audio.stop()
	if status_label:
		status_label.text = "VEHICLE DESTROYED  •  Tow recovery required"


func _add_car_detail_package(parent: Node3D, is_suv: bool) -> void:
	var glass := Color(0.045, 0.095, 0.13)
	var trim := Color(0.035, 0.04, 0.045)
	var chrome := Color(0.62, 0.68, 0.72)
	var red := Color(0.82, 0.035, 0.025)
	var cabin_height := 0.92 if is_suv else 0.78
	var cabin_length := 1.0 if is_suv else 0.78
	# Front windshield and rear glass.
	var windshield := _box(parent, Vector3(1.38, 0.055, 0.62 if is_suv else 0.52), Vector3(0.0, cabin_height, -0.88), glass)
	windshield.name = "DamagePart_Front_Windshield"
	_register_vehicle_damage_part(windshield, "front_windshield")
	windshield.rotation.x = -0.42
	var rear_glass := _box(parent, Vector3(1.30, 0.055, 0.42), Vector3(0.0, cabin_height, 0.78), glass)
	rear_glass.name = "DamagePart_Rear_Windshield"
	_register_vehicle_damage_part(rear_glass, "rear_windshield")
	rear_glass.rotation.x = 0.38
	# Side windows, mirrors, door handles and lower side skirts.
	for side in [-1.0, 1.0]:
		var side_window := _box(parent, Vector3(0.035, 0.42 if is_suv else 0.32, 0.78 if is_suv else 0.62), Vector3(side * 0.79, cabin_height, -0.12), glass)
		side_window.name = "DamagePart_%s_Window" % ("Driver" if side < 0.0 else "Passenger")
		_register_vehicle_damage_part(side_window, "driver_window" if side < 0.0 else "passenger_window")
		var mirror := _box(parent, Vector3(0.20, 0.10, 0.22), Vector3(side * 1.02, 0.58, -0.78), trim)
		mirror.name = "DamagePart_%s_Mirror" % ("Driver" if side < 0.0 else "Passenger")
		_register_vehicle_damage_part(mirror, "driver_mirror" if side < 0.0 else "passenger_mirror")
		_box(parent, Vector3(0.07, 0.07, 0.24), Vector3(side * 1.015, 0.22, 0.25), chrome)
		_box(parent, Vector3(0.10, 0.16, 2.45), Vector3(side * 0.96, -0.25, 0.0), trim)
	# Front grille, bumper, rear bumper, exhaust tips and tail lamps.
	_box(parent, Vector3(0.92, 0.20, 0.075), Vector3(0.0, -0.12, -1.94), trim)
	for line_y in [-0.18, -0.12, -0.06]:
		_box(parent, Vector3(0.72, 0.018, 0.02), Vector3(0.0, line_y, -2.0), chrome)
	var front_bumper := _box(parent, Vector3(1.88, 0.16, 0.18), Vector3(0.0, -0.30, -1.88), trim)
	front_bumper.name = "DamagePart_Front_Bumper"
	_register_vehicle_damage_part(front_bumper, "front_bumper")
	var rear_bumper := _box(parent, Vector3(1.88, 0.16, 0.18), Vector3(0.0, -0.30, 1.88), trim)
	rear_bumper.name = "DamagePart_Rear_Bumper"
	_register_vehicle_damage_part(rear_bumper, "rear_bumper")
	for side in [-1.0, 1.0]:
		var tail := _box(parent, Vector3(0.42, 0.16, 0.07), Vector3(side * 0.68, 0.12, 1.94), red)
		tail.name = "DamagePart_%s_Rear_Lamp" % ("Driver" if side < 0.0 else "Passenger")
		_register_vehicle_damage_part(tail, "rear_left_lamp" if side < 0.0 else "rear_right_lamp")
		var tail_material := _mat(red)
		tail_material.emission_enabled = true
		tail_material.emission = red
		tail_material.emission_energy_multiplier = 0.45
		tail.material_override = tail_material
		var exhaust := _box(parent, Vector3(0.18, 0.10, 0.18), Vector3(side * 0.62, -0.27, 1.98), chrome)
		exhaust.material_override = _mat(chrome)
	# Subtle roof panel and hood creases add body definition.
	_box(parent, Vector3(0.72, 0.025, 0.72), Vector3(0.0, cabin_height + 0.27, 0.02), trim)
	for side in [-1.0, 1.0]:
		_box(parent, Vector3(0.035, 0.018, 0.72), Vector3(side * 0.56, 0.37, -1.28), chrome)

func _add_premium_vehicle_details(parent: Node3D, is_suv: bool) -> void:
	var dark_trim := _mat(Color(0.025, 0.032, 0.04))
	dark_trim.roughness = 0.34
	var bright_trim := _mat(Color(0.62, 0.69, 0.74))
	bright_trim.metallic = 0.78
	bright_trim.roughness = 0.24
	# Sculpted hood creases, front splitter, lower grille and rear diffuser.
	for side in [-1.0, 1.0]:
		var hood_line := _box(parent, Vector3(0.035, 0.018, 0.88), Vector3(side * 0.60, 0.365, -1.12), Color(0.30, 0.32, 0.34))
		hood_line.material_override = bright_trim
		_box(parent, Vector3(0.07, 0.16, 0.30), Vector3(side * 0.84, -0.28, -1.86), Color(0.04, 0.05, 0.06))
		_box(parent, Vector3(0.08, 0.13, 0.22), Vector3(side * 0.84, -0.27, 1.86), Color(0.04, 0.05, 0.06))
		var handle := _box(parent, Vector3(0.035, 0.055, 0.22), Vector3(side * 1.015, 0.28, -0.18), Color(0.72, 0.76, 0.79))
		handle.material_override = bright_trim
		_box(parent, Vector3(0.045, 0.035, 0.92), Vector3(side * 1.005, -0.29, 0.18), Color(0.035, 0.04, 0.045))
	# Front plate, rear plate and small roof antenna.
	var plate_size := Vector3(0.58, 0.16, 0.025) if not is_suv else Vector3(0.62, 0.17, 0.025)
	_box(parent, plate_size, Vector3(0.0, -0.12, -2.035), Color(0.82, 0.84, 0.82))
	_box(parent, plate_size, Vector3(0.0, -0.12, 2.025), Color(0.82, 0.84, 0.82))
	var antenna := MeshInstance3D.new()
	var antenna_mesh := CylinderMesh.new()
	antenna_mesh.top_radius = 0.012
	antenna_mesh.bottom_radius = 0.025
	antenna_mesh.height = 0.28
	antenna.mesh = antenna_mesh
	antenna.position = Vector3(0.0, 1.28 if is_suv else 1.05, 0.58)
	antenna.material_override = dark_trim
	parent.add_child(antenna)
	# A subtle rear diffuser and exhaust surround complete the lower body.
	_box(parent, Vector3(1.45, 0.12, 0.16), Vector3(0.0, -0.34, 1.91), Color(0.035, 0.04, 0.045))
	for fin_x in [-0.48, -0.16, 0.16, 0.48]:
		_box(parent, Vector3(0.045, 0.13, 0.20), Vector3(fin_x, -0.39, 1.88), Color(0.075, 0.08, 0.09))
	# Framed side glazing and visible door shut-lines add scale and panel definition.
	var pillar_material := _mat(Color(0.035, 0.045, 0.055))
	var seal_material := _mat(Color(0.12, 0.15, 0.17))
	var window_y := 0.93 if is_suv else 0.79
	var window_width := 0.055 if is_suv else 0.045
	for side in [-1.0, 1.0]:
		for pillar_z in [-0.58, 0.18, 0.78]:
			var pillar := _box(parent, Vector3(window_width, 0.47 if is_suv else 0.34, 0.075), Vector3(side * 0.805, window_y, pillar_z), Color(0.035, 0.045, 0.055))
			pillar.material_override = pillar_material
		for seam_z in [-0.72, 0.52]:
			var door_seam := _box(parent, Vector3(0.018, 0.40 if is_suv else 0.31, 0.018), Vector3(side * 1.006, 0.02, seam_z), Color(0.12, 0.15, 0.17))
			door_seam.material_override = seal_material
	# Add subtle side mirrors with reflective glass faces.
	for side in [-1.0, 1.0]:
		var mirror_glass := _box(parent, Vector3(0.025, 0.105, 0.16), Vector3(side * 1.115, 0.57, -0.72), Color(0.32, 0.48, 0.56))
		mirror_glass.material_override = bright_trim



func _add_vehicle_form_details(parent: Node3D, is_suv: bool) -> void:
	# Curved fender volumes soften the slab-sided placeholder body and visually
	# blend the wheel openings into the side panels without adding heavy geometry.
	for side in [-1.0, 1.0]:
		for wheel_z in [-1.20, 1.20]:
			var fender := _character_sphere(parent, 0.34 if is_suv else 0.29, Vector3(side * 0.91, -0.015, wheel_z), Color(0.12, 0.14, 0.16))
			fender.name = "Body_Fender_Flare_%s_%s" % [str(int(side)), str(int(wheel_z))]
			fender.scale = Vector3(0.62, 0.72 if is_suv else 0.62, 1.48)
			fender.material_override = _mat(Color(0.045, 0.052, 0.06))
		var side_marker := _box(parent, Vector3(0.035, 0.075, 0.19), Vector3(side * 1.012, 0.12, -1.48), Color(0.95, 0.48, 0.12))
		side_marker.name = "Front_Wing_Side_Marker"
		var lower_sill := _box(parent, Vector3(0.07, 0.11, 1.62), Vector3(side * 0.99, -0.34, 0.0), Color(0.035, 0.04, 0.048))
		lower_sill.name = "Sculpted_Lower_Side_Sill"
	# Hood vents, front intake dividers and rear bumper reflectors.
	for side in [-1.0, 1.0]:
		var hood_vent := _box(parent, Vector3(0.22, 0.025, 0.34), Vector3(side * 0.70, 0.365, -1.28), Color(0.025, 0.03, 0.035))
		hood_vent.name = "Hood_Heat_Extractor"
		var reflector := _box(parent, Vector3(0.24, 0.055, 0.025), Vector3(side * 0.70, -0.22, 2.015), Color(0.78, 0.035, 0.025))
		reflector.name = "Rear_Bumper_Reflector"
	for grille_index in range(5):
		var grille_bar := _box(parent, Vector3(0.68, 0.018, 0.018), Vector3(0.0, -0.13 + float(grille_index) * 0.045, -2.015), Color(0.28, 0.32, 0.35))
		grille_bar.name = "Front_Grille_Horizontal_Slat"
	if is_suv:
		for side in [-1.0, 1.0]:
			var roof_rail := _box(parent, Vector3(0.055, 0.07, 2.35), Vector3(side * 0.70, 1.48, 0.05), Color(0.16, 0.18, 0.20))
			roof_rail.name = "SUV_Roof_Rail"
	else:
		for side in [-1.0, 1.0]:
			var side_vent := _box(parent, Vector3(0.035, 0.18, 0.28), Vector3(side * 1.012, 0.02, 0.84), Color(0.025, 0.03, 0.035))
			side_vent.name = "Sport_Front_Fender_Vent"




func _prepare_imported_sedan_wheels(model: Node3D) -> void:
	# Build four wheel pivots from the imported GLB's actual tire mesh bounds.
	# Do not guess chassis coordinates: a guessed pivot offset was the reason
	# the wheels could detach from the body when the imported scene was nested.
	var source_names := ["Rubber performance tire", "Forged alloy rim", "Wheel hub", "Forged spoke", "Ventilated brake rotor"]
	var sources: Array[MeshInstance3D] = []
	var source_transforms: Array[Transform3D] = []
	for source_name in source_names:
		var source := model.find_child(source_name, true, false) as MeshInstance3D
		if source == null or source.mesh == null:
			push_warning("Sport sedan wheel source mesh is missing: " + source_name)
			return
		var model_space_transform: Transform3D = model.global_transform.affine_inverse() * source.global_transform
		sources.append(source)
		source_transforms.append(model_space_transform)
	var tire_mesh := sources[0]
	var tire_model_transform := source_transforms[0]
	var tire_center := tire_model_transform * tire_mesh.mesh.get_aabb().get_center()
	# The original GLB contains one authored wheel assembly. Mirror its measured
	# wheel-center coordinates to create the four corners of the same chassis.
	var wheel_x := absf(tire_center.x)
	var wheel_z := absf(tire_center.z)
	if wheel_x < 0.2 or wheel_z < 0.2:
		push_warning("Sport sedan tire bounds do not provide a valid wheel center; keeping imported wheels unchanged.")
		return
	var wheel_centers := [
		Vector3(-wheel_x, tire_center.y, -wheel_z),
		Vector3(wheel_x, tire_center.y, -wheel_z),
		Vector3(-wheel_x, tire_center.y, wheel_z),
		Vector3(wheel_x, tire_center.y, wheel_z)
	]
	var pivots: Array[Node3D] = []
	for wheel_index in range(wheel_centers.size()):
		var pivot := Node3D.new()
		pivot.name = ["GLB_Wheel_Pivot_FL", "GLB_Wheel_Pivot_FR", "GLB_Wheel_Pivot_RL", "GLB_Wheel_Pivot_RR"][wheel_index]
		pivot.position = wheel_centers[wheel_index]
		pivot.set_meta("base_y", pivot.position.y)
		model.add_child(pivot)
		for source_index in range(sources.size()):
			var wheel_mesh: MeshInstance3D
			if wheel_index == 0:
				wheel_mesh = sources[source_index]
				wheel_mesh.reparent(pivot, false)
			else:
				wheel_mesh = sources[source_index].duplicate() as MeshInstance3D
				pivot.add_child(wheel_mesh)
			var source_transform := source_transforms[source_index]
			var local_offset := source_transform.origin - tire_center
			wheel_mesh.transform = Transform3D(source_transform.basis, local_offset)
			# The authored wheel faces outward on the right side (+X). Mirror
			# the left-side assemblies so their alloy faces point outward too.
			if wheel_index == 0 or wheel_index == 2:
				wheel_mesh.scale.x *= -1.0
			if wheel_index > 0:
				wheel_mesh.name = source_names[source_index] + "_Wheel_%d" % wheel_index
		pivots.append(pivot)
	model.set_meta("glb_wheel_pivots", pivots)
	model.set_meta("glb_wheels_rebuilt", true)




func _remove_procedural_sedan_light_refs() -> void:
	# Keep the SUV and imported sedan lights in their shared control arrays,
	# but remove references to the now-hidden procedural sedan lamps.
	for lamp in headlight_nodes.duplicate():
		if lamp.get_parent() == car:
			headlight_nodes.erase(lamp)
	for lamp in headlamp_meshes.duplicate():
		if lamp.get_parent() == car:
			headlamp_meshes.erase(lamp)
	for lamp in brake_lamps.duplicate():
		if lamp.get_parent() == car:
			brake_lamps.erase(lamp)
	for lamp in reverse_lamps.duplicate():
		if lamp.get_parent() == car:
			reverse_lamps.erase(lamp)
	for lamp in turn_signal_lamps.duplicate():
		if lamp.get_parent() == car:
			turn_signal_lamps.erase(lamp)



func _setup_imported_sedan_cabin(model: Node3D) -> void:
	# The recovered sedan has a dashboard and seats but no steering wheel mesh.
	# Add a lightweight, visible cockpit wheel and screen to complete the cabin.
	var steering_column := MeshInstance3D.new()
	steering_column.name = "Cabin_Steering_Column"
	var column_mesh := CylinderMesh.new()
	column_mesh.top_radius = 0.028
	column_mesh.bottom_radius = 0.038
	column_mesh.height = 0.22
	steering_column.mesh = column_mesh
	steering_column.position = Vector3(-0.43, 0.91, -0.69)
	steering_column.rotation.x = PI * 0.5
	steering_column.material_override = _mat(Color(0.035, 0.04, 0.045))
	model.add_child(steering_column)
	var steering_wheel := MeshInstance3D.new()
	steering_wheel.name = "Cabin_Steering_Wheel"
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.125
	wheel_mesh.outer_radius = 0.16
	steering_wheel.mesh = wheel_mesh
	steering_wheel.position = Vector3(-0.43, 0.99, -0.78)
	steering_wheel.rotation.x = PI * 0.5
	var wheel_material := _mat(Color(0.045, 0.05, 0.055))
	wheel_material.roughness = 0.42
	steering_wheel.material_override = wheel_material
	model.add_child(steering_wheel)
	model.set_meta("cabin_steering_wheel", steering_wheel)
	var gear_pivot := Node3D.new()
	gear_pivot.name = "Cabin_Gear_Selector_Animated"
	gear_pivot.position = Vector3(0.0, 0.86, -0.40)
	model.add_child(gear_pivot)
	_box(gear_pivot, Vector3(0.10, 0.20, 0.10), Vector3(0.0, 0.09, 0.0), Color(0.12, 0.13, 0.14))
	_character_sphere(gear_pivot, 0.052, Vector3(0.0, 0.20, 0.0), Color(0.30, 0.32, 0.34))
	gear_selector_visual = gear_pivot
	var wheel_hub := _character_sphere(model, 0.045, Vector3(-0.43, 0.99, -0.78), Color(0.28, 0.30, 0.32))
	wheel_hub.name = "Cabin_Steering_Wheel_Hub"
	var screen := _box(model, Vector3(0.28, 0.11, 0.025), Vector3(0.0, 0.96, -0.745), Color(0.035, 0.13, 0.18))
	screen.name = "Cabin_Infotainment_Display"
	var screen_material := _mat(Color(0.035, 0.13, 0.18))
	screen_material.emission_enabled = true
	screen_material.emission = Color(0.025, 0.10, 0.16)
	screen_material.emission_energy_multiplier = 0.22
	screen.material_override = screen_material
	var gear_base := _box(model, Vector3(0.13, 0.035, 0.14), Vector3(0.0, 0.83, -0.18), Color(0.08, 0.09, 0.10))
	gear_base.name = "Cabin_Gear_Selector_Base"
	var gear_knob := _character_sphere(model, 0.04, Vector3(0.0, 0.91, -0.18), Color(0.22, 0.24, 0.26))
	gear_knob.name = "Cabin_Gear_Selector_Knob"


func _setup_imported_sedan_lighting(model: Node3D) -> void:
	# Apply the runtime headlight toggle to both imported lamp meshes.
	var front_headlamps := model.find_children("LED headlamp*", "MeshInstance3D", true, false)
	for front_headlamp_node in front_headlamps:
		var front_headlamp := front_headlamp_node as MeshInstance3D
		if front_headlamp == null:
			continue
		var head_material := _mat(Color(0.82, 0.91, 1.0))
		head_material.emission_enabled = true
		head_material.emission = Color(0.72, 0.86, 1.0)
		head_material.emission_energy_multiplier = 0.7 if headlights_enabled else 0.0
		front_headlamp.material_override = head_material
		headlamp_meshes.append(front_headlamp)
	for side in [-1.0, 1.0]:
		var spotlight := SpotLight3D.new()
		spotlight.name = "Imported_Sedan_Headlight_Spot_L" if side < 0.0 else "Imported_Sedan_Headlight_Spot_R"
		spotlight.position = Vector3(side * 0.58, 0.83, -2.05)
		spotlight.light_energy = 1.8
		spotlight.spot_range = 30.0
		spotlight.spot_angle = 34.0
		spotlight.visible = headlights_enabled
		model.add_child(spotlight)
		headlight_nodes.append(spotlight)
	var rear_lamps := model.find_children("Rear LED lamp*", "MeshInstance3D", true, false)
	for rear_lamp_node in rear_lamps:
		var rear_lamp := rear_lamp_node as MeshInstance3D
		if rear_lamp == null:
			continue
		var brake_material := _mat(Color(0.72, 0.025, 0.018))
		brake_material.emission_enabled = true
		brake_material.emission = Color(1.0, 0.012, 0.006)
		brake_material.emission_energy_multiplier = 0.35
		rear_lamp.material_override = brake_material
		brake_lamps.append(rear_lamp)
	for side in [-1.0, 1.0]:
		var reverse_lamp := _box(model, Vector3(0.13, 0.045, 0.025), Vector3(side * 0.72, 0.72, 2.18), Color(0.82, 0.86, 0.88))
		reverse_lamp.name = "Imported_Sedan_Reverse_Lamp_L" if side < 0.0 else "Imported_Sedan_Reverse_Lamp_R"
		var reverse_material := _mat(Color(0.82, 0.86, 0.88))
		reverse_material.emission_enabled = true
		reverse_material.emission = Color(0.82, 0.86, 0.92)
		reverse_lamp.material_override = reverse_material
		reverse_lamps.append(reverse_lamp)
	for side in [-1.0, 1.0]:
		for z_pos in [-2.16, 2.14]:
			var signal_lamp := _box(model, Vector3(0.12, 0.045, 0.025), Vector3(side * 0.82, 0.77, z_pos), Color(1.0, 0.36, 0.025))
			signal_lamp.name = "Imported_Sedan_Turn_Signal_%s_%s" % ["L" if side < 0.0 else "R", "F" if z_pos < 0.0 else "R"]
			var signal_material := _mat(Color(1.0, 0.32, 0.018))
			signal_material.emission_enabled = true
			signal_material.emission = Color(1.0, 0.24, 0.01)
			signal_material.emission_energy_multiplier = 0.0
			signal_lamp.material_override = signal_material
			turn_signal_lamps.append(signal_lamp)


func _update_imported_sedan_wheels(delta: float) -> void:
	if not is_instance_valid(sport_model) or selected_suv:
		return
	var pivots: Array = sport_model.get_meta("glb_wheel_pivots", [])
	if pivots.size() != 4:
		return
	var wheel_spin := -speed * delta / 0.39 if driving else 0.0
	var suspension: Variant = vehicle_dynamics_model.call("get_suspension_offsets")
	for wheel_index in range(pivots.size()):
		var pivot := pivots[wheel_index] as Node3D
		pivot.rotation.x += wheel_spin
		pivot.rotation.y = -steer_input * 0.35 if driving and wheel_index < 2 else 0.0
		if wheel_index < suspension.size():
			pivot.position.y = float(pivot.get_meta("base_y", pivot.position.y)) + float(suspension[wheel_index])
	var steering_wheel := sport_model.get_meta("cabin_steering_wheel") as Node3D
	if steering_wheel != null:
		steering_wheel.rotation.z = -steer_input * 0.62 if driving else 0.0
	if is_instance_valid(gear_selector_visual):
		var gear_target := -0.20 if throttle_input < 0.0 else float(engine_gear - 1) * 0.035
		gear_selector_visual.rotation.x = lerpf(gear_selector_visual.rotation.x, gear_target, 0.22) if driving else lerpf(gear_selector_visual.rotation.x, 0.0, 0.12)


func _add_vehicle_interior_details(parent: Node3D, is_suv: bool) -> void:
	# Cabin geometry is visible through the windshield and side glazing.
	var upholstery := _mat(Color(0.045, 0.052, 0.061))
	upholstery.roughness = 0.82
	var piping := _mat(Color(0.20, 0.22, 0.24))
	var dashboard := _box(parent, Vector3(1.48, 0.22, 0.24), Vector3(0.0, 0.55, -0.72), Color(0.035, 0.042, 0.05))
	dashboard.name = "Cabin_Dashboard"
	dashboard.material_override = upholstery
	var instrument_cluster := _box(parent, Vector3(0.42, 0.12, 0.16), Vector3(-0.48, 0.69, -0.60), Color(0.018, 0.025, 0.03))
	instrument_cluster.name = "Cabin_Instrument_Cluster"
	var infotainment := _box(parent, Vector3(0.34, 0.18, 0.025), Vector3(0.0, 0.67, -0.855), Color(0.035, 0.12, 0.16))
	infotainment.name = "Cabin_Infotainment_Display"
	var console := _box(parent, Vector3(0.32, 0.18, 0.78), Vector3(0.0, 0.30, -0.04), Color(0.055, 0.062, 0.07))
	console.name = "Cabin_Center_Console"
	var gear_base := _box(parent, Vector3(0.15, 0.035, 0.18), Vector3(0.0, 0.405, -0.25), Color(0.12, 0.13, 0.14))
	gear_base.name = "Cabin_Gear_Selector_Base"
	var gear_knob_pivot := Node3D.new()
	gear_knob_pivot.name = "Cabin_Gear_Selector_Animated"
	gear_knob_pivot.position = Vector3(0.0, 0.405, -0.25)
	parent.add_child(gear_knob_pivot)
	var gear_knob := _character_sphere(gear_knob_pivot, 0.045, Vector3(0.0, 0.085, 0.0), Color(0.28, 0.30, 0.32))
	gear_knob.name = "Cabin_Gear_Selector_Knob"
	gear_selector_visual = gear_knob_pivot if not is_suv else gear_selector_visual
	var steering_column := MeshInstance3D.new()
	steering_column.name = "Cabin_Steering_Column"
	var column_mesh := CylinderMesh.new()
	column_mesh.top_radius = 0.035
	column_mesh.bottom_radius = 0.045
	column_mesh.height = 0.30
	steering_column.mesh = column_mesh
	steering_column.position = Vector3(-0.48, 0.61, -0.49)
	steering_column.rotation.x = PI * 0.5
	steering_column.material_override = upholstery
	parent.add_child(steering_column)
	var steering_wheel := MeshInstance3D.new()
	steering_wheel.name = "Cabin_Steering_Wheel"
	var wheel_mesh := TorusMesh.new()
	wheel_mesh.inner_radius = 0.125
	wheel_mesh.outer_radius = 0.165
	steering_wheel.mesh = wheel_mesh
	steering_wheel.position = Vector3(-0.48, 0.72, -0.55)
	steering_wheel.rotation.x = PI * 0.5
	steering_wheel.material_override = piping
	parent.add_child(steering_wheel)
	# Two separate front bucket seats, each with a cushion, backrest and headrest.
	for seat_x in [-0.43, 0.43]:
		var seat_base := _box(parent, Vector3(0.58, 0.16, 0.58), Vector3(seat_x, 0.18, -0.02), Color(0.045, 0.052, 0.061))
		seat_base.name = "Cabin_Front_Seat_Cushion"
		seat_base.material_override = upholstery
		var seat_back := _box(parent, Vector3(0.58, 0.66, 0.20), Vector3(seat_x, 0.57, 0.20), Color(0.045, 0.052, 0.061))
		seat_back.name = "Cabin_Front_Seat_Backrest"
		seat_back.material_override = upholstery
		var headrest := _box(parent, Vector3(0.34, 0.20, 0.18), Vector3(seat_x, 1.00, 0.23), Color(0.045, 0.052, 0.061))
		headrest.name = "Cabin_Front_Seat_Headrest"
		headrest.material_override = upholstery
		for bolster_side in [-1.0, 1.0]:
			var bolster := _box(parent, Vector3(0.075, 0.48, 0.22), Vector3(seat_x + bolster_side * 0.25, 0.58, 0.18), Color(0.065, 0.074, 0.085))
			bolster.name = "Cabin_Seat_Bolster"
			bolster.material_override = piping
		var belt := _box(parent, Vector3(0.035, 0.58, 0.025), Vector3(seat_x + 0.15, 0.55, 0.075), Color(0.22, 0.20, 0.15))
		belt.name = "Cabin_Seat_Belt"
		belt.rotation.z = -0.22
	# Rear passenger bench and two headrests.
	var rear_cushion := _box(parent, Vector3(1.18, 0.17, 0.48), Vector3(0.0, 0.18, 1.02), Color(0.045, 0.052, 0.061))
	rear_cushion.name = "Cabin_Rear_Seat_Cushion"
	rear_cushion.material_override = upholstery
	var rear_back := _box(parent, Vector3(1.18, 0.52, 0.20), Vector3(0.0, 0.53, 1.27), Color(0.045, 0.052, 0.061))
	rear_back.name = "Cabin_Rear_Seat_Backrest"
	rear_back.material_override = upholstery
	for head_x in [-0.36, 0.36]:
		var rear_headrest := _box(parent, Vector3(0.30, 0.18, 0.16), Vector3(head_x, 0.88, 1.30), Color(0.045, 0.052, 0.061))
		rear_headrest.name = "Cabin_Rear_Headrest"
		rear_headrest.material_override = upholstery
	# Inner door cards and arm rests make the cabin feel enclosed.
	for side in [-1.0, 1.0]:
		var door_card := _box(parent, Vector3(0.10, 0.42, 1.36), Vector3(side * 0.76, 0.30, 0.16), Color(0.035, 0.042, 0.05))
		door_card.name = "Cabin_Inner_Door_Card"
		door_card.material_override = upholstery
		var arm_rest := _box(parent, Vector3(0.12, 0.08, 0.46), Vector3(side * 0.70, 0.40, 0.16), Color(0.075, 0.082, 0.09))
		arm_rest.name = "Cabin_Door_Arm_Rest"
		arm_rest.material_override = piping
	if is_suv:
		var cargo_floor := _box(parent, Vector3(1.25, 0.08, 0.42), Vector3(0.0, 0.12, 1.68), Color(0.035, 0.04, 0.046))
		cargo_floor.name = "Cabin_SUV_Cargo_Floor"


func _add_performance_wheel_details(wheel_pivots: Array[Node3D]) -> void:
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.255
	disc_mesh.bottom_radius = 0.255
	disc_mesh.height = 0.045
	var disc_material := _mat(Color(0.24, 0.27, 0.29))
	disc_material.metallic = 0.88
	disc_material.roughness = 0.32
	var caliper_material := _mat(Color(0.78, 0.12, 0.055))
	var spoke_material := _mat(Color(0.66, 0.72, 0.77))
	spoke_material.metallic = 0.9
	spoke_material.roughness = 0.2
	var hub_material := _mat(Color(0.82, 0.84, 0.85))
	hub_material.metallic = 0.95
	hub_material.roughness = 0.16
	for wheel_pivot in wheel_pivots:
		var side := signf(wheel_pivot.position.x)
		var disc := MeshInstance3D.new()
		disc.name = "Performance_Brake_Disc"
		disc.mesh = disc_mesh
		disc.rotation.z = PI / 2.0
		disc.position.x = side * 0.075
		disc.material_override = disc_material
		wheel_pivot.add_child(disc)
		var caliper := _box(wheel_pivot, Vector3(0.10, 0.22, 0.14), Vector3(side * 0.105, 0.12, 0.0), Color(0.78, 0.12, 0.055))
		caliper.name = "Performance_Brake_Caliper"
		caliper.material_override = caliper_material
		for spoke_index in range(5):
			var spoke := _box(wheel_pivot, Vector3(0.045, 0.29, 0.052), Vector3(side * 0.19, 0.0, 0.0), Color(0.66, 0.72, 0.77))
			spoke.name = "Alloy_Spoke_%d" % spoke_index
			spoke.rotation.x = TAU * float(spoke_index) / 5.0
			spoke.material_override = spoke_material
		var hub := MeshInstance3D.new()
		hub.name = "Alloy_Center_Hub"
		hub.mesh = SphereMesh.new()
		(hub.mesh as SphereMesh).radius = 0.085
		(hub.mesh as SphereMesh).height = 0.17
		hub.position.x = side * 0.205
		hub.material_override = hub_material
		wheel_pivot.add_child(hub)


func _make_tone_wav(frequency: float, duration: float, engine_tone: bool) -> AudioStreamWAV:
	var sample_rate := 22050
	var frames := int(sample_rate * duration)
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / float(sample_rate)
		var envelope := 1.0 if engine_tone else (1.0 - float(i) / float(frames))
		var fundamental := sin(TAU * frequency * t)
		var harmonic := sin(TAU * frequency * 2.02 * t) * (0.22 if engine_tone else 0.12)
		var low := sin(TAU * frequency * 0.5 * t) * (0.18 if engine_tone else 0.0)
		var sample := clampf((fundamental * 0.52 + harmonic + low) * envelope * 0.32, -1.0, 1.0)
		bytes.encode_s16(i * 2, int(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = bytes
	if engine_tone:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = frames
	return stream

func _build_vehicle_audio() -> void:
	# Keep the engine and horn attached to the vehicle so sound follows it through the city.
	engine_audio = AudioStreamPlayer3D.new()
	engine_audio.name = "Spatial_Procedural_Engine_Audio"
	engine_audio.stream = _make_tone_wav(82.0, 0.5, true)
	engine_audio.volume_db = -19.0
	engine_audio.position = Vector3(0.0, 0.42, -0.78)
	engine_audio.unit_size = 8.0
	engine_audio.max_distance = 72.0
	car.add_child(engine_audio)
	exhaust_audio = AudioStreamPlayer3D.new()
	exhaust_audio.name = "Spatial_Procedural_Exhaust_Audio"
	exhaust_audio.stream = _make_tone_wav(48.0, 0.65, true)
	exhaust_audio.volume_db = -25.0
	exhaust_audio.position = Vector3(0.0, 0.22, 1.72)
	exhaust_audio.unit_size = 7.0
	exhaust_audio.max_distance = 54.0
	car.add_child(exhaust_audio)
	horn_audio = AudioStreamPlayer3D.new()
	horn_audio.name = "Spatial_Procedural_Horn_Audio"
	horn_audio.stream = _make_tone_wav(440.0, 0.32, false)
	horn_audio.volume_db = -8.0
	horn_audio.position = Vector3(0.0, 0.52, -1.82)
	horn_audio.unit_size = 7.0
	horn_audio.max_distance = 95.0
	car.add_child(horn_audio)

	# CC0 field recordings are preferred when the generated asset pack is present;
	# procedural tones remain as a safe fallback for editor-only runs.
	var recorded_engine_path := "res://Assets/Audio/vehicle_engine_cc0.ogg"
	if ResourceLoader.exists(recorded_engine_path):
		var recorded_engine := load(recorded_engine_path) as AudioStreamOggVorbis
		if recorded_engine != null:
			recorded_engine.loop = true
			engine_audio.stream = recorded_engine
			engine_audio.name = "Spatial_Recorded_CC0_Engine_Audio"
	gear_shift_audio = AudioStreamPlayer3D.new()
	gear_shift_audio.name = "Spatial_Recorded_Gear_Shift_Audio"
	gear_shift_audio.position = Vector3(0.0, 0.55, 0.10)
	gear_shift_audio.volume_db = -12.0
	gear_shift_audio.unit_size = 4.0
	gear_shift_audio.max_distance = 18.0
	var gear_stream_path := "res://Assets/Audio/vehicle_gear_shift_cc0.ogg"
	if ResourceLoader.exists(gear_stream_path):
		gear_shift_audio.stream = load(gear_stream_path) as AudioStream
	car.add_child(gear_shift_audio)
	recorded_exhaust_audio = AudioStreamPlayer3D.new()
	recorded_exhaust_audio.name = "Spatial_Recorded_Exhaust_Rev_Audio"
	recorded_exhaust_audio.position = Vector3(0.0, 0.22, 1.72)
	recorded_exhaust_audio.volume_db = -18.0
	recorded_exhaust_audio.unit_size = 7.0
	recorded_exhaust_audio.max_distance = 58.0
	var exhaust_stream_path := "res://Assets/Audio/vehicle_exhaust_cc0.ogg"
	if ResourceLoader.exists(exhaust_stream_path):
		recorded_exhaust_audio.stream = load(exhaust_stream_path) as AudioStream
	car.add_child(recorded_exhaust_audio)

func _press_horn() -> void:
	if not driving:
		return
	horn_pressed = true
	if horn_audio and not horn_audio.playing:
		horn_audio.play()

func _release_horn() -> void:
	horn_pressed = false
	if horn_audio and horn_audio.playing:
		horn_audio.stop()

func _update_wheel_visuals(delta: float) -> void:
	wheel_roll = fposmod(wheel_roll + speed * delta / 0.34, TAU)
	if bike_selected:
		var bike_suspension: Array = vehicle_dynamics_model.call("get_suspension_offsets")
		for index in range(bike_wheel_pivots.size()):
			var bp := bike_wheel_pivots[index]
			bp.rotation.x = wheel_roll
			bp.rotation.y = steering_visual * 0.18 if index == 0 else 0.0
			var spring_index := 0 if index == 0 else 2
			if spring_index < bike_suspension.size():
				bp.position.y = -0.17 + float(bike_suspension[spring_index])
		return
	var pivots := sport_wheel_pivots if not selected_suv else suv_wheel_pivots
	var suspension: Array = vehicle_dynamics_model.call("get_suspension_offsets")
	for index in range(pivots.size()):
		var pivot := pivots[index]
		pivot.rotation.x = wheel_roll
		pivot.rotation.y = steering_visual * 0.42 if pivot.position.z < 0.0 else 0.0
		var suspension_offset := float(suspension[index]) if index < suspension.size() else 0.0
		var road_bump := sin(wheel_roll * 0.5 + float(index % 2) * PI) * minf(absf(speed) / 30.0, 1.0) * 0.008
		pivot.position.y = -0.25 + suspension_offset + road_bump

func _build_player_vehicle_door() -> void:
	# Driver-side front door: a lightweight hinged panel shared by both selectable car bodies.
	vehicle_door_pivot = Node3D.new()
	vehicle_door_pivot.name = "Player_Vehicle_Driver_Door_Hinge"
	vehicle_door_pivot.position = Vector3(-1.0, 0.12, -0.92)
	car.add_child(vehicle_door_pivot)
	var door_panel := _box(vehicle_door_pivot, Vector3(0.10, 0.78, 1.05), Vector3(-0.035, 0.0, 0.52), Color(0.12, 0.16, 0.20))
	door_panel.name = "Driver_Door_Outer_Panel"
	_register_vehicle_damage_part(door_panel, "driver_door")
	var door_window := _box(vehicle_door_pivot, Vector3(0.075, 0.36, 0.92), Vector3(-0.025, 0.48, 0.52), Color(0.10, 0.24, 0.31))
	door_window.name = "Driver_Door_Window"
	_register_vehicle_damage_part(door_window, "driver_window")
	var passenger_door := _box(car, Vector3(0.08, 0.66, 1.02), Vector3(1.005, -0.03, -0.40), Color(0.12, 0.16, 0.20))
	passenger_door.name = "Passenger_Door_Outer_Panel"
	_register_vehicle_damage_part(passenger_door, "passenger_door")
	var passenger_window := _box(car, Vector3(0.045, 0.34, 0.90), Vector3(0.995, 0.48, -0.40), Color(0.10, 0.24, 0.31))
	passenger_window.name = "Passenger_Door_Window"
	_register_vehicle_damage_part(passenger_window, "passenger_window")
	var door_trim := _box(vehicle_door_pivot, Vector3(0.12, 0.035, 1.0), Vector3(-0.035, 0.20, 0.52), Color(0.72, 0.76, 0.80))
	door_trim.name = "Driver_Door_Chrome_Trim"
	var door_area := Area3D.new()
	door_area.name = "Driver_Door_Impact_Area"
	door_area.position = Vector3(-0.035, 0.0, 0.52)
	door_area.collision_layer = 0
	door_area.collision_mask = 1
	door_area.monitoring = false
	door_area.monitorable = false
	var door_area_shape := CollisionShape3D.new()
	var door_box := BoxShape3D.new()
	door_box.size = Vector3(0.30, 0.82, 1.12)
	door_area_shape.shape = door_box
	door_area.add_child(door_area_shape)
	vehicle_door_pivot.add_child(door_area)
	vehicle_door_damage_area = door_area
	door_area.body_entered.connect(_on_vehicle_door_obstacle_entered)
	vehicle_door_pivot.rotation.y = 0.0
	vehicle_door_open = false
	vehicle_door_jammed = false
	vehicle_door_detached = false

func _set_vehicle_door_open(is_open: bool) -> void:
	vehicle_door_open = is_open and not vehicle_door_detached
	if is_instance_valid(vehicle_door_damage_area):
		vehicle_door_damage_area.monitoring = vehicle_door_open


func _on_vehicle_door_obstacle_entered(body: Node3D) -> void:
	if not vehicle_door_open or vehicle_door_detached or body == car or body == player:
		return
	var relative_velocity := Vector3(0.0, 0.0, 2.6)
	if body is CharacterBody3D:
		relative_velocity = -(body as CharacterBody3D).velocity
	elif body is RigidBody3D:
		relative_velocity = -(body as RigidBody3D).linear_velocity
	var contact := car.to_local(vehicle_door_damage_area.global_position)
	var impact: Dictionary = vehicle_damage_model.apply_impact(contact, relative_velocity)
	if impact.is_empty():
		vehicle_damage_model.part_health["driver_door"] = maxf(0.0, float(vehicle_damage_model.part_health["driver_door"]) - 8.0)
	elif String(impact.get("part", "")) != "driver_door":
		vehicle_damage_model.part_health["driver_door"] = maxf(0.0, float(vehicle_damage_model.part_health["driver_door"]) - maxf(4.0, float(impact.get("component_loss", 0.0))))
	vehicle_door_jammed = true
	if float(vehicle_damage_model.part_health["driver_door"]) <= 0.0:
		vehicle_door_detached = true
		vehicle_door_open = false
		vehicle_door_pivot.visible = false
		if is_instance_valid(vehicle_door_damage_area):
			vehicle_door_damage_area.monitoring = false
		status_label.text = "DOOR TORN OFF  •  Driver door destroyed"
	else:
		status_label.text = "DOOR JAMMED  •  Repair required at a service station"
	_update_vehicle_damage_visuals()
	_save_game_settings()


func _make_vehicle_lights(parent: Node3D) -> void:
	for x in [-0.68, 0.68]:
		var head := _box(parent, Vector3(0.42, 0.16, 0.06), Vector3(x, 0.12, -1.93), Color(1.0, 0.88, 0.58))
		head.name = "DamagePart_%s_Front_Headlamp" % ("Driver" if x < 0.0 else "Passenger")
		_register_vehicle_damage_part(head, "front_left_headlamp" if x < 0.0 else "front_right_headlamp")
		var head_material := _mat(Color(1.0, 0.88, 0.58))
		head_material.emission_enabled = true
		head_material.emission = Color(1.0, 0.78, 0.38)
		head_material.emission_energy_multiplier = 0.7
		head.material_override = head_material
		headlamp_meshes.append(head)
		var drl := _box(parent, Vector3(0.34, 0.025, 0.035), Vector3(x, 0.235, -1.94), Color(0.78, 0.88, 1.0))
		drl.name = "Vehicle_Daytime_Running_Light"
		var drl_material := _mat(Color(0.78, 0.88, 1.0))
		drl_material.emission_enabled = true
		drl_material.emission = Color(0.72, 0.84, 1.0)
		drl_material.emission_energy_multiplier = 0.45
		drl.material_override = drl_material
		for projector_offset in [-0.10, 0.10]:
			var projector := _character_sphere(parent, 0.065, Vector3(x + projector_offset, 0.12, -1.982), Color(0.9, 0.96, 1.0))
			projector.name = "Vehicle_LED_Projector"
			projector.scale = Vector3(1.0, 0.72, 0.36)
			var projector_material := _mat(Color(0.9, 0.96, 1.0))
			projector_material.emission_enabled = true
			projector_material.emission = Color(0.78, 0.90, 1.0)
			projector_material.emission_energy_multiplier = 0.55
			projector.material_override = projector_material
		var headlight := SpotLight3D.new()
		headlight.position = Vector3(x * 0.72, 0.16, -1.72)
		headlight.light_color = Color(1.0, 0.86, 0.62)
		headlight.light_energy = 2.2
		headlight.spot_range = 24.0
		headlight.spot_angle = 34.0
		headlight.shadow_enabled = false
		parent.add_child(headlight)
		headlight_nodes.append(headlight)
		var reverse_lamp := _box(parent, Vector3(0.22, 0.12, 0.06), Vector3(x, 0.12, 1.94), Color(0.8, 0.82, 0.78))
		var reverse_material := _mat(Color(0.8, 0.82, 0.78))
		reverse_material.emission_enabled = true
		reverse_material.emission = Color(0.8, 0.82, 0.78)
		reverse_material.emission_energy_multiplier = 0.0
		reverse_lamp.material_override = reverse_material
		reverse_lamps.append(reverse_lamp)
		var tail := _box(parent, Vector3(0.42, 0.18, 0.07), Vector3(x, 0.12, 1.93), Color(0.42, 0.025, 0.02))
		var tail_material := _mat(Color(0.42, 0.025, 0.02))
		tail_material.emission_enabled = true
		tail_material.emission = Color(0.8, 0.015, 0.01)
		tail_material.emission_energy_multiplier = 0.35
		tail.material_override = tail_material
		brake_lamps.append(tail)
		for tailbar_index in range(3):
			var tailbar := _box(parent, Vector3(0.30, 0.022, 0.025), Vector3(x, 0.055 + float(tailbar_index) * 0.065, 1.982), Color(1.0, 0.035, 0.018))
			tailbar.name = "Vehicle_Rear_LED_Signature"
			var tailbar_material := _mat(Color(0.82, 0.025, 0.015))
			tailbar_material.emission_enabled = true
			tailbar_material.emission = Color(1.0, 0.012, 0.006)
			tailbar_material.emission_energy_multiplier = 0.35
			tailbar.material_override = tailbar_material
		for lamp_z in [-1.94, 1.94]:
			var indicator := _box(parent, Vector3(0.14, 0.12, 0.07), Vector3(x * 0.78, 0.12, lamp_z), Color(0.95, 0.42, 0.04))
			var indicator_material := _mat(Color(0.95, 0.42, 0.04))
			indicator_material.emission_enabled = true
			indicator_material.emission = Color(1.0, 0.32, 0.015)
			indicator_material.emission_energy_multiplier = 0.0
			indicator.material_override = indicator_material
			turn_signal_lamps.append(indicator)

func _update_reverse_lights(active: bool) -> void:
	for lamp in reverse_lamps:
		var material := lamp.material_override as StandardMaterial3D
		if material:
			material.albedo_color = Color(0.8, 0.82, 0.78) if active else Color(0.16, 0.17, 0.18)
			material.emission_energy_multiplier = 1.5 if active else 0.0

func _toggle_headlights() -> void:
	headlights_enabled = not headlights_enabled
	for light in headlight_nodes:
		light.visible = headlights_enabled
	for lamp in headlamp_meshes:
		var material := lamp.material_override as StandardMaterial3D
		if material:
			material.emission_energy_multiplier = 0.7 if headlights_enabled else 0.0
	status_label.text = "LIGHTS  •  %s" % ("ON" if headlights_enabled else "OFF")
	_save_game_settings()

func _set_turn_signal_mode(mode: int) -> void:
	turn_signal_mode = posmod(mode, 4)
	var labels := ["AUTO", "LEFT", "RIGHT", "HAZARD"]
	if is_instance_valid(status_label):
		status_label.text = "SIGNALS  •  %s" % labels[turn_signal_mode]

func _toggle_left_signal() -> void:
	_set_turn_signal_mode(0 if turn_signal_mode == 1 else 1)

func _toggle_right_signal() -> void:
	_set_turn_signal_mode(0 if turn_signal_mode == 2 else 2)

func _toggle_hazard_lights() -> void:
	_set_turn_signal_mode(0 if turn_signal_mode == 3 else 3)

func _set_handbrake(active: bool) -> void:
	handbrake_pressed = active

func _update_turn_signals(delta: float) -> void:
	signal_blink_timer += delta
	var automatic_active := turn_signal_mode == 0 and absf(steer_input) > 0.25 and absf(speed) > 1.0
	var blink_on := fposmod(signal_blink_timer, 0.8) < 0.4
	for lamp in turn_signal_lamps:
		var is_left_side := lamp.position.x < 0.0
		var selected_side := turn_signal_mode == 3 or (turn_signal_mode == 1 and is_left_side) or (turn_signal_mode == 2 and not is_left_side) or (automatic_active and ((steer_input < -0.25 and is_left_side) or (steer_input > 0.25 and not is_left_side)))
		var material := lamp.material_override as StandardMaterial3D
		if material:
			material.emission_energy_multiplier = 2.0 if selected_side and blink_on else 0.0

func _update_brake_lights(active: bool) -> void:
	for lamp in brake_lamps:
		var material := lamp.material_override as StandardMaterial3D
		if material:
			material.emission_energy_multiplier = 2.2 if active else 0.35

func _make_rim(parent: Node3D, side: float, depth: float) -> MeshInstance3D:
	var rim := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.22
	cylinder.bottom_radius = 0.22
	cylinder.height = 0.10
	rim.mesh = cylinder
	rim.position = Vector3(side * 0.13, 0.0, depth)
	rim.rotation.z = PI / 2.0
	rim.material_override = _mat(rim_colors[rim_index])
	parent.add_child(rim)
	return rim

func _build_traffic() -> void:
	var traffic_tire_mesh := CylinderMesh.new()
	traffic_tire_mesh.top_radius = 0.31
	traffic_tire_mesh.bottom_radius = 0.31
	traffic_tire_mesh.height = 0.18
	var traffic_rim_mesh := CylinderMesh.new()
	traffic_rim_mesh.top_radius = 0.16
	traffic_rim_mesh.bottom_radius = 0.16
	traffic_rim_mesh.height = 0.20
	var traffic_tire_material := _city_material(Color(0.025, 0.03, 0.035))
	var traffic_rim_material := _city_material(Color(0.52, 0.58, 0.62))
	traffic_rim_material.metallic = 0.72
	traffic_rim_material.roughness = 0.28
	var traffic_glass_material := _city_material(Color(0.045, 0.11, 0.15))
	traffic_glass_material.metallic = 0.24
	traffic_glass_material.roughness = 0.22
	for i in range(10):
		var traffic := AnimatableBody3D.new()
		traffic.name = "Traffic_%d" % i
		traffic.position = Vector3(-2.0 if i % 2 == 0 else 2.0, 0.55, -42.0 + float(i) * 16.8)
		traffic.rotation.y = PI if i % 2 == 0 else 0.0
		add_child(traffic)
		var traffic_palette: Array[Color] = [Color(0.12, 0.42, 0.82), Color(0.82, 0.72, 0.18), Color(0.82, 0.82, 0.78), Color(0.16, 0.58, 0.38), Color(0.72, 0.30, 0.12), Color(0.18, 0.32, 0.48), Color(0.78, 0.79, 0.76), Color(0.92, 0.91, 0.82), Color(0.86, 0.10, 0.055), Color(0.22, 0.28, 0.34)]
		var paint: Color = traffic_palette[i]
		var body_size := Vector3(1.65, 0.62, 3.0)
		var cabin_size := Vector3(1.25, 0.48, 1.35)
		var cabin_position := Vector3(0, 0.5, -0.15)
		var collision_size := Vector3(1.7, 0.8, 3.1)
		if i == 1:
			body_size = Vector3(1.78, 0.76, 3.35)
			cabin_size = Vector3(1.48, 0.70, 1.95)
			cabin_position = Vector3(0, 0.66, -0.12)
			collision_size = Vector3(1.82, 0.98, 3.45)
		elif i == 2:
			body_size = Vector3(1.82, 1.02, 4.35)
			cabin_size = Vector3(1.64, 0.88, 3.70)
			cabin_position = Vector3(0, 0.90, -0.05)
			collision_size = Vector3(1.88, 1.28, 4.45)
		elif i == 3:
			body_size = Vector3(1.42, 0.56, 1.95)
			cabin_size = Vector3(1.30, 0.66, 1.52)
			cabin_position = Vector3(0, 0.61, -0.04)
			collision_size = Vector3(1.48, 0.96, 2.05)
		elif i == 4:
			body_size = Vector3(1.72, 0.82, 3.85)
			cabin_size = Vector3(1.52, 0.78, 2.45)
			cabin_position = Vector3(0, 0.72, -0.12)
			collision_size = Vector3(1.78, 1.08, 3.95)
		elif i == 5:
			body_size = Vector3(1.82, 0.62, 3.85)
			cabin_size = Vector3(1.48, 0.76, 1.72)
			cabin_position = Vector3(0, 0.68, -0.62)
			collision_size = Vector3(1.88, 0.92, 3.95)
		elif i == 6 or i == 7:
			body_size = Vector3(1.92, 0.86, 4.35)
			cabin_size = Vector3(1.72, 1.02, 2.45)
			cabin_position = Vector3(0, 0.92, -0.58)
			collision_size = Vector3(2.0, 1.18, 4.45)
		elif i == 8:
			body_size = Vector3(2.05, 1.12, 5.25)
			cabin_size = Vector3(1.84, 1.15, 2.05)
			cabin_position = Vector3(0, 1.05, -1.18)
			collision_size = Vector3(2.12, 1.38, 5.35)
		elif i == 9:
			body_size = Vector3(2.12, 1.18, 6.10)
			cabin_size = Vector3(1.86, 1.10, 2.15)
			cabin_position = Vector3(0, 1.10, -1.72)
			collision_size = Vector3(2.20, 1.42, 6.20)
		_city_box(traffic, body_size, Vector3.ZERO, paint)
		var traffic_collision := CollisionShape3D.new()
		var traffic_shape := BoxShape3D.new()
		traffic_shape.size = collision_size
		traffic_collision.shape = traffic_shape
		traffic.add_child(traffic_collision)
		_city_box(traffic, cabin_size, cabin_position, Color(0.12, 0.20, 0.28))
		# Side glazing, windshields and rear glass break up the single-box cabin.
		for side in [-1.0, 1.0]:
			_city_box(traffic, Vector3(0.045, 0.30, 0.78), Vector3(side * 0.64, 0.57, -0.16), traffic_glass_material.albedo_color)
			_city_box(traffic, Vector3(0.045, 0.28, 0.34), Vector3(side * 0.64, 0.56, 0.42), traffic_glass_material.albedo_color)
		_city_box(traffic, Vector3(1.18, 0.28, 0.055), Vector3(0.0, 0.58, -0.84), traffic_glass_material.albedo_color)
		_city_box(traffic, Vector3(1.12, 0.25, 0.055), Vector3(0.0, 0.57, 0.57), traffic_glass_material.albedo_color)
		# Four rubber tyres and metallic hubs are shared across all traffic vehicles.
		var wheel_positions: Array[Vector2] = [
			Vector2(-0.86, -0.96), Vector2(0.86, -0.96),
			Vector2(-0.86, 0.96), Vector2(0.86, 0.96)
		]
		if i == 1:
			wheel_positions = [Vector2(-0.90, -1.08), Vector2(0.90, -1.08), Vector2(-0.90, 1.08), Vector2(0.90, 1.08)]
		elif i == 2:
			wheel_positions = [Vector2(-0.91, -1.62), Vector2(0.91, -1.62), Vector2(-0.91, 1.62), Vector2(0.91, 1.62)]
		elif i == 3:
			wheel_positions = [Vector2(-0.53, 0.48), Vector2(0.53, 0.48), Vector2(0.0, -0.68)]
		elif i == 4 or i == 5:
			wheel_positions = [Vector2(-0.88, -1.18), Vector2(0.88, -1.18), Vector2(-0.88, 1.18), Vector2(0.88, 1.18)]
		elif i == 6 or i == 7:
			wheel_positions = [Vector2(-0.96, -1.30), Vector2(0.96, -1.30), Vector2(-0.96, 1.30), Vector2(0.96, 1.30)]
		elif i == 8:
			wheel_positions = [Vector2(-1.02, -1.90), Vector2(1.02, -1.90), Vector2(-1.02, 1.90), Vector2(1.02, 1.90)]
		elif i == 9:
			wheel_positions = [Vector2(-1.05, -2.20), Vector2(1.05, -2.20), Vector2(-1.05, 0.0), Vector2(1.05, 0.0), Vector2(-1.05, 2.20), Vector2(1.05, 2.20)]
		for wheel_position in wheel_positions:
			var wheel_x := wheel_position.x
			var wheel_z := wheel_position.y
			var wheel_pivot := Node3D.new()
			wheel_pivot.position = Vector3(wheel_x, -0.22, wheel_z)
			wheel_pivot.set_meta("spin_direction", 1.0 if i % 2 == 0 else -1.0)
			traffic.add_child(wheel_pivot)
			var tyre := MeshInstance3D.new()
			tyre.mesh = traffic_tire_mesh
			tyre.rotation.z = PI * 0.5
			tyre.material_override = traffic_tire_material
			wheel_pivot.add_child(tyre)
			var hub := MeshInstance3D.new()
			hub.mesh = traffic_rim_mesh
			hub.rotation.z = PI * 0.5
			hub.material_override = traffic_rim_material
			wheel_pivot.add_child(hub)
			traffic_wheel_pivots.append(wheel_pivot)
		# Distinct local silhouettes: taxi sign, SUV rails, bus windows and CNG cage.
		if i == 0:
			_city_box(traffic, Vector3(0.48, 0.16, 0.22), Vector3(0, 0.88, -0.12), Color(0.95, 0.78, 0.12))
			_city_box(traffic, Vector3(0.36, 0.025, 0.16), Vector3(0, 0.97, -0.12), Color(0.08, 0.08, 0.07))
		elif i == 1:
			for rail_x in [-0.58, 0.58]:
				_city_box(traffic, Vector3(0.055, 0.055, 1.62), Vector3(rail_x, 1.06, -0.10), Color(0.08, 0.09, 0.10))
		elif i == 2:
			for side in [-1.0, 1.0]:
				for window_index in range(4):
					var window_z := -1.35 + float(window_index) * 0.88
					_city_box(traffic, Vector3(0.045, 0.46, 0.62), Vector3(side * 0.835, 0.91, window_z), traffic_glass_material.albedo_color)
			_city_box(traffic, Vector3(0.82, 0.22, 0.08), Vector3(0, 1.40, -2.18), Color(0.92, 0.72, 0.10))
		elif i == 3:
			for side in [-1.0, 1.0]:
				_city_box(traffic, Vector3(0.055, 0.64, 0.055), Vector3(side * 0.68, 0.62, -0.06), Color(0.90, 0.72, 0.10))
				_city_box(traffic, Vector3(0.055, 0.64, 0.055), Vector3(side * 0.68, 0.62, 0.66), Color(0.90, 0.72, 0.10))
			_city_box(traffic, Vector3(1.28, 0.08, 1.52), Vector3(0, 1.02, -0.04), Color(0.08, 0.30, 0.18))
			_city_box(traffic, Vector3(1.20, 0.05, 1.42), Vector3(0, 0.98, -0.04), Color(0.82, 0.70, 0.12))
		elif i == 4:
			_city_box(traffic, Vector3(1.58, 0.10, 2.30), Vector3(0.0, 1.16, 0.18), Color(0.88, 0.84, 0.72))
			_city_box(traffic, Vector3(0.055, 0.42, 0.72), Vector3(-0.88, 0.78, 0.40), traffic_glass_material.albedo_color)
			_city_box(traffic, Vector3(0.055, 0.42, 0.72), Vector3(0.88, 0.78, 0.40), traffic_glass_material.albedo_color)
		elif i == 5:
			_city_box(traffic, Vector3(1.52, 0.12, 1.42), Vector3(0.0, 0.58, 1.12), Color(0.12, 0.15, 0.18))
			for bed_side in [-1.0, 1.0]:
				_city_box(traffic, Vector3(0.10, 0.42, 1.45), Vector3(bed_side * 0.78, 0.82, 1.10), paint.darkened(0.18))
		elif i == 6:
			_city_box(traffic, Vector3(1.58, 0.10, 2.10), Vector3(0.0, 1.40, -0.28), Color(0.92, 0.92, 0.86))
			_city_box(traffic, Vector3(1.62, 0.16, 0.08), Vector3(0.0, 1.45, -0.28), Color(0.10, 0.32, 0.62))
		elif i == 7:
			_city_box(traffic, Vector3(1.72, 0.14, 0.10), Vector3(0.0, 1.48, -0.45), Color(0.92, 0.92, 0.86))
			for side in [-1.0, 1.0]:
				_city_box(traffic, Vector3(0.08, 0.18, 0.08), Vector3(side * 0.58, 1.52, -0.45), Color(0.92, 0.025, 0.02))
		elif i == 8:
			_city_box(traffic, Vector3(1.88, 0.12, 3.10), Vector3(0.0, 1.55, 0.78), Color(0.15, 0.17, 0.18))
			for side in [-1.0, 1.0]:
				_city_box(traffic, Vector3(0.10, 0.68, 3.0), Vector3(side * 0.94, 1.50, 0.78), Color(0.18, 0.20, 0.22))
		elif i == 9:
			_city_box(traffic, Vector3(1.96, 0.12, 3.65), Vector3(0.0, 1.66, 1.05), Color(0.16, 0.18, 0.20))
			for side in [-1.0, 1.0]:
				_city_box(traffic, Vector3(0.10, 0.78, 3.60), Vector3(side * 0.98, 1.60, 1.05), paint.darkened(0.12))
		# Front lamps and individually controlled rear brake lamps.
		var brake_material := _city_material(Color(0.72, 0.035, 0.025)).duplicate() as StandardMaterial3D
		brake_material.emission_enabled = true
		brake_material.emission = Color(0.95, 0.015, 0.008)
		brake_material.emission_energy_multiplier = 0.18
		var car_brake_lamps: Array[MeshInstance3D] = []
		for lamp_x in [-0.52, 0.52]:
			_city_box(traffic, Vector3(0.30, 0.12, 0.055), Vector3(lamp_x, 0.08, -1.53), Color(1.0, 0.83, 0.48))
			var brake_lamp := _city_box(traffic, Vector3(0.30, 0.12, 0.055), Vector3(lamp_x, 0.08, 1.53), Color(0.72, 0.035, 0.025))
			brake_lamp.material_override = brake_material
			car_brake_lamps.append(brake_lamp)
		traffic_brake_lamps.append(car_brake_lamps)
		traffic.set_meta("traffic_speed", 0.0)
		traffic.set_meta("traffic_target_speed", 5.0 + float(i % 2) * 1.5)
		_city_box(traffic, Vector3(1.58, 0.14, 0.16), Vector3(0.0, -0.22, -1.48), Color(0.08, 0.09, 0.10))
		_city_box(traffic, Vector3(1.58, 0.14, 0.16), Vector3(0.0, -0.22, 1.48), Color(0.08, 0.09, 0.10))
		# Replace the generic traffic shell with a purpose-built GLB class when available.
		var traffic_asset_names := ["Traffic_Sedan", "Traffic_SUV", "Traffic_Microbus", "Traffic_CNG", "Traffic_Pickup", "Traffic_MPV"]
		var authored_traffic: Node3D = _instantiate_world_asset(traffic_asset_names[i], traffic) if i < traffic_asset_names.size() else null
		if i == 6 or i == 7:
			_city_box(traffic, Vector3(0.92, 0.16, 0.28), Vector3(0.0, 1.58, -0.45), Color(0.95, 0.86, 0.22))
			_city_box(traffic, Vector3(0.22, 0.055, 0.12), Vector3(-0.34, 1.68, -0.45), Color(0.95, 0.04, 0.02))
			_city_box(traffic, Vector3(0.22, 0.055, 0.12), Vector3(0.34, 1.68, -0.45), Color(0.04, 0.18, 0.95))
		if i == 8 or i == 9:
			_city_box(traffic, Vector3(0.86, 0.16, 0.30), Vector3(0.0, 1.68, -1.55), Color(0.95, 0.84, 0.18))
		if authored_traffic != null:
			for old_visual in traffic.get_children():
				if old_visual is MeshInstance3D and not car_brake_lamps.has(old_visual):
					old_visual.visible = false
		traffic_cars.append(traffic)


func _build_checkpoint() -> void:
	checkpoint = Node3D.new()
	checkpoint.name = "FirstMissionCheckpoint"
	checkpoint.position = mission_points[mission_index]
	add_child(checkpoint)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.12
	torus.outer_radius = 1.7
	ring.mesh = torus
	ring.material_override = _mat(Color(0.12, 0.95, 0.72))
	ring.rotation_degrees.x = 90
	checkpoint.add_child(ring)
	var beacon := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.08
	cylinder.bottom_radius = 0.08
	cylinder.height = 3.0
	beacon.mesh = cylinder
	beacon.position.y = 1.5
	beacon.material_override = _mat(Color(0.12, 0.95, 0.72, 0.35))
	checkpoint.add_child(beacon)
	checkpoint_tag = Label3D.new()
	checkpoint_tag.text = mission_names[mission_index]
	checkpoint_tag.position = Vector3(0, 3.2, 0)
	checkpoint_tag.font_size = 32
	checkpoint_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	checkpoint.add_child(checkpoint_tag)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 7, 11)
	camera.current = true
	camera.fov = 70
	add_child(camera)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	# MadOut2-inspired landscape driving layout: steering on the left, pedals on the right.
	# Controls use screen-corner anchors so they remain reachable across phone aspect ratios.
	var left := _make_button("◀", 72)
	left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left.position = Vector2(22, -104)
	left.custom_minimum_size = Vector2(72, 72)
	left.size = Vector2(72, 72)
	_style_drive_control(left, Color(0.25, 0.78, 0.98))
	layer.add_child(left)
	var right := _make_button("▶", 72)
	right.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	right.position = Vector2(104, -104)
	right.custom_minimum_size = Vector2(72, 72)
	right.size = Vector2(72, 72)
	_style_drive_control(right, Color(0.25, 0.78, 0.98))
	layer.add_child(right)

	# Accelerator is the largest pedal; brake and reverse sit just to its left.
	var forward := _make_button("▲", 92)
	forward.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	forward.position = Vector2(-104, -116)
	forward.custom_minimum_size = Vector2(92, 92)
	forward.size = Vector2(92, 92)
	_style_drive_control(forward, Color(0.28, 0.88, 0.55))
	layer.add_child(forward)
	var brake := _make_button("BRAKE", 76)
	brake.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	brake.position = Vector2(-190, -92)
	brake.custom_minimum_size = Vector2(72, 72)
	brake.size = Vector2(72, 72)
	_style_drive_control(brake, Color(1.0, 0.36, 0.28))
	layer.add_child(brake)
	var back := _make_button("REV", 76)
	back.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	back.position = Vector2(-190, -174)
	back.custom_minimum_size = Vector2(72, 58)
	back.size = Vector2(72, 58)
	_style_drive_control(back, Color(1.0, 0.72, 0.28))
	layer.add_child(back)

	# Compact secondary actions stay above the pedals, away from the driving thumb zone.
	var nitro := _make_button("NITRO", 68)
	nitro.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	nitro.position = Vector2(-100, -222)
	nitro.custom_minimum_size = Vector2(68, 46)
	nitro.size = Vector2(68, 46)
	layer.add_child(nitro)
	var drift := _make_button("DRIFT", 68)
	drift.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	drift.position = Vector2(-176, -222)
	drift.custom_minimum_size = Vector2(68, 46)
	drift.size = Vector2(68, 46)
	layer.add_child(drift)
	var horn := _make_button("HORN", 68)
	horn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	horn.position = Vector2(-252, -222)
	horn.custom_minimum_size = Vector2(68, 46)
	horn.size = Vector2(68, 46)
	layer.add_child(horn)
	handbrake_button = _make_button("HANDBRAKE", 78)
	handbrake_button.name = "HandbrakeButton"
	handbrake_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	handbrake_button.position = Vector2(-276, -168)
	handbrake_button.custom_minimum_size = Vector2(78, 46)
	handbrake_button.size = Vector2(78, 46)
	layer.add_child(handbrake_button)

	var enter := _make_button("ENTER", 112)
	enter.custom_minimum_size = Vector2(112, 54)
	enter.size = Vector2(112, 54)
	enter.focus_mode = Control.FOCUS_NONE
	# The custom touch handler owns this button; native GUI handling would double-toggle it.
	enter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	enter.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	enter.position = Vector2(-126, -286)
	enter_exit_button = enter
	layer.add_child(enter)

	vehicle_buttons = [left, right, forward, back, brake, drift, nitro, horn, handbrake_button]
	steering_buttons = [left, right]
	left.button_down.connect(_press_left)
	left.button_up.connect(_release_left)
	right.button_down.connect(_press_right)
	right.button_up.connect(_release_right)
	forward.button_down.connect(_press_forward)
	forward.button_up.connect(_release_forward)
	back.button_down.connect(_press_reverse)
	back.button_up.connect(_release_reverse)
	brake.button_down.connect(func(): brake_pressed = true)
	brake.button_up.connect(func(): brake_pressed = false)
	enter.pressed.connect(_toggle_vehicle)
	nitro.button_down.connect(func(): nitro_pressed = true)
	nitro.button_up.connect(func(): nitro_pressed = false)
	drift.button_down.connect(func(): drift_pressed = true)
	drift.button_up.connect(func(): drift_pressed = false)
	horn.button_down.connect(_press_horn)
	horn.button_up.connect(_release_horn)
	handbrake_button.button_down.connect(func(): _set_handbrake(true))
	handbrake_button.button_up.connect(func(): _set_handbrake(false))
	garage_scroll = ScrollContainer.new()
	# Keep the vehicle/character customization drawer below the top-left HUD.
	# This avoids colliding with the top-right clock/zoom controls and lower action buttons.
	garage_scroll.set_anchors_preset(Control.PRESET_TOP_LEFT)
	garage_scroll.position = Vector2(12, 112)
	garage_scroll.size = Vector2(166, 190)
	garage_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer.add_child(garage_scroll)
	var garage_panel := VBoxContainer.new()
	garage_panel.custom_minimum_size = Vector2(154, 0)
	garage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garage_panel.add_theme_constant_override("separation", 4)
	garage_scroll.add_child(garage_panel)
	steering_mode_button = _make_button("STEER: BUTTONS", 140)
	steering_mode_button.custom_minimum_size.y = 42
	garage_panel.add_child(steering_mode_button)
	steering_mode_button.pressed.connect(_toggle_steering_mode)
	character_button = _make_button("CHAR: " + character_names[character_index], 128)
	character_button.custom_minimum_size.y = 42
	garage_panel.add_child(character_button)
	character_button.pressed.connect(_cycle_character)

	wardrobe_button = _make_button("OUTFIT: ORIGINAL", 128)
	wardrobe_button.custom_minimum_size.y = 42
	garage_panel.add_child(wardrobe_button)
	wardrobe_button.pressed.connect(_cycle_character_outfit)
	var paint := _make_button("PAINT", 128)
	var next_car := _make_button("NEXT CAR", 128)
	var silver := _make_button("SILVER", 128)
	var finish := _make_button("FINISH: GLOSS", 128)
	var rims := _make_button("RIMS: SILVER", 128)
	var spoiler := _make_button("SPOILER: ON", 128)
	var lights := _make_button("LIGHTS: ON", 128)
	var left_signal_button := _make_button("SIGNAL: LEFT", 128)
	left_signal_button.name = "SignalLeftButton"
	var right_signal_button := _make_button("SIGNAL: RIGHT", 128)
	right_signal_button.name = "SignalRightButton"
	var hazard_signal_button := _make_button("HAZARD LIGHTS", 128)
	hazard_signal_button.name = "HazardLightsButton"
	engine_upgrade_button = _make_button("ENGINE: STOCK" if engine_upgrade_level == 0 else "ENGINE: STAGE %d" % engine_upgrade_level, 128)
	fuel_efficiency_button = _make_button("ECO TUNE: STOCK" if fuel_efficiency_level == 0 else "ECO TUNE: STAGE %d" % fuel_efficiency_level, 128)
	var mix_color := ColorPickerButton.new()
	mix_color.text = "MIX COLOR"
	mix_color.custom_minimum_size = Vector2(128, 46)
	mix_color.color = Color(0.25, 0.55, 0.9)
	mix_color.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mix_color.add_theme_font_size_override("font_size", 15)
	garage_panel.add_child(paint)
	garage_panel.add_child(next_car)
	garage_panel.add_child(silver)
	garage_panel.add_child(finish)
	garage_panel.add_child(mix_color)
	garage_panel.add_child(rims)
	garage_panel.add_child(spoiler)
	garage_panel.add_child(lights)
	garage_panel.add_child(left_signal_button)
	garage_panel.add_child(right_signal_button)
	garage_panel.add_child(hazard_signal_button)
	garage_panel.add_child(engine_upgrade_button)
	garage_panel.add_child(fuel_efficiency_button)
	paint.pressed.connect(_cycle_car_paint)
	next_car.pressed.connect(_cycle_vehicle_model)
	silver.pressed.connect(_apply_silver_paint)
	finish.pressed.connect(_cycle_paint_finish)
	mix_color.color_changed.connect(_apply_custom_car_color)
	rims.pressed.connect(_cycle_rim_color)
	spoiler.pressed.connect(_toggle_spoiler)
	lights.pressed.connect(_toggle_headlights)
	left_signal_button.pressed.connect(_toggle_left_signal)
	right_signal_button.pressed.connect(_toggle_right_signal)
	hazard_signal_button.pressed.connect(_toggle_hazard_lights)
	engine_upgrade_button.pressed.connect(_upgrade_engine)
	fuel_efficiency_button.pressed.connect(_upgrade_fuel_efficiency)
	steering_wheel = VirtualSteeringWheel.new()
	steering_wheel.name = "VirtualSteeringWheel"
	steering_wheel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	steering_wheel.position = Vector2(18, -300)
	steering_wheel.size = Vector2(184, 184)
	steering_wheel.steering_changed.connect(_set_wheel_steering)
	layer.add_child(steering_wheel)
	steering_wheel.visible = false
	move_joystick = VirtualMoveJoystick.new()
	move_joystick.name = "OnFootMoveJoystick"
	move_joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	move_joystick.position = Vector2(18, -190)
	move_joystick.size = Vector2(156, 156)
	move_joystick.direction_changed.connect(_set_move)
	layer.add_child(move_joystick)
	# On-foot actions use a matching right-side two-button cluster.
	var onfoot_action_panel := GridContainer.new()
	onfoot_action_panel.columns = 2
	onfoot_action_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	onfoot_action_panel.position = Vector2(-196, -132)
	onfoot_action_panel.size = Vector2(184, 112)
	onfoot_action_panel.add_theme_constant_override("h_separation", 6)
	onfoot_action_panel.add_theme_constant_override("v_separation", 6)
	layer.add_child(onfoot_action_panel)
	var run_button := _make_button("RUN", 90)
	run_button.custom_minimum_size = Vector2(90, 52)
	onfoot_action_panel.add_child(run_button)
	run_button.button_down.connect(func(): run_pressed = true)
	run_button.button_up.connect(func(): run_pressed = false)
	var jump_button := _make_button("JUMP", 90)
	jump_button.custom_minimum_size = Vector2(90, 52)
	onfoot_action_panel.add_child(jump_button)
	jump_button.pressed.connect(func(): jump_requested = true)
	shop_interaction_button = _make_button("OPEN SHOP", 112)
	shop_interaction_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	shop_interaction_button.position = Vector2(-178, -220)
	shop_interaction_button.size = Vector2(156, 48)
	shop_interaction_button.custom_minimum_size = Vector2(156, 48)
	layer.add_child(shop_interaction_button)
	shop_interaction_button.visible = false
	shop_interaction_button.pressed.connect(_toggle_shop_door)
	shop_purchase_button = _make_button("BUY WATER $20", 156)
	shop_purchase_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	shop_purchase_button.position = Vector2(-178, -278)
	shop_purchase_button.size = Vector2(156, 48)
	shop_purchase_button.custom_minimum_size = Vector2(156, 48)
	layer.add_child(shop_purchase_button)
	shop_purchase_button.visible = false
	shop_purchase_button.pressed.connect(_buy_shop_water)
	shop_drink_button = _make_button("DRINK WATER", 156)
	shop_drink_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	shop_drink_button.position = Vector2(-178, -394)
	shop_drink_button.size = Vector2(156, 48)
	shop_drink_button.custom_minimum_size = Vector2(156, 48)
	layer.add_child(shop_drink_button)
	shop_drink_button.visible = false
	shop_drink_button.pressed.connect(_drink_shop_water)
	shop_snack_button = _make_button("BUY SNACK $35", 156)
	shop_snack_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	shop_snack_button.position = Vector2(-178, -336)
	shop_snack_button.size = Vector2(156, 48)
	shop_snack_button.custom_minimum_size = Vector2(156, 48)
	layer.add_child(shop_snack_button)
	shop_snack_button.visible = false
	shop_snack_button.pressed.connect(_buy_shop_snack)
	snack_eat_button = _make_button("EAT SNACK", 156)
	snack_eat_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	snack_eat_button.position = Vector2(-178, -452)
	snack_eat_button.size = Vector2(156, 48)
	snack_eat_button.custom_minimum_size = Vector2(156, 48)
	layer.add_child(snack_eat_button)
	snack_eat_button.visible = false
	snack_eat_button.pressed.connect(_eat_shop_snack)
	service_button = _make_button("SERVICE", 156)
	service_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	service_button.position = Vector2(-178, -510)
	service_button.size = Vector2(156, 48)
	service_button.custom_minimum_size = Vector2(156, 48)
	layer.add_child(service_button)
	service_button.visible = false
	service_button.pressed.connect(_service_vehicle)
	fuel_grade_button = _make_button("FUEL: REGULAR", 156)
	fuel_grade_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	fuel_grade_button.position = Vector2(-178, -568)
	fuel_grade_button.size = Vector2(156, 44)
	fuel_grade_button.custom_minimum_size = Vector2(156, 44)
	layer.add_child(fuel_grade_button)
	fuel_grade_button.visible = false
	fuel_grade_button.pressed.connect(_cycle_fuel_grade)
	refuel_button = _make_button("REFUEL", 156)
	refuel_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	refuel_button.position = Vector2(-178, -618)
	refuel_button.size = Vector2(156, 44)
	refuel_button.custom_minimum_size = Vector2(156, 44)
	layer.add_child(refuel_button)
	refuel_button.visible = false
	refuel_button.pressed.connect(_refuel_vehicle)
	property_action_button = _make_button("PROPERTY", 170)
	property_action_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	property_action_button.position = Vector2(-178, -670)
	property_action_button.size = Vector2(170, 46)
	property_action_button.custom_minimum_size = Vector2(170, 46)
	layer.add_child(property_action_button)
	property_action_button.visible = false
	property_action_button.pressed.connect(_interact_with_property)
	property_exit_button = _make_button("EXIT PROPERTY", 190)
	property_exit_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	property_exit_button.position = Vector2(12, 500)
	property_exit_button.size = Vector2(190, 44)
	property_exit_button.custom_minimum_size = Vector2(190, 44)
	layer.add_child(property_exit_button)
	property_exit_button.visible = false
	property_exit_button.pressed.connect(_exit_property_interior)
	property_floor_up_button = _make_button("ELEVATOR  •  UP", 190)
	property_floor_up_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	property_floor_up_button.position = Vector2(12, 552)
	property_floor_up_button.size = Vector2(190, 44)
	property_floor_up_button.custom_minimum_size = Vector2(190, 44)
	layer.add_child(property_floor_up_button)
	property_floor_up_button.visible = false
	property_floor_up_button.pressed.connect(_move_property_floor_up)
	property_floor_down_button = _make_button("ELEVATOR  •  DOWN", 190)
	property_floor_down_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	property_floor_down_button.position = Vector2(12, 604)
	property_floor_down_button.size = Vector2(190, 44)
	property_floor_down_button.custom_minimum_size = Vector2(190, 44)
	layer.add_child(property_floor_down_button)
	property_floor_down_button.visible = false
	property_floor_down_button.pressed.connect(_move_property_floor_down)
	institution_action_button = _make_button("CITY SERVICE", 204)
	institution_action_button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	institution_action_button.position = Vector2(22, -190)
	institution_action_button.size = Vector2(204, 46)
	institution_action_button.custom_minimum_size = Vector2(204, 46)
	layer.add_child(institution_action_button)
	institution_action_button.visible = false
	institution_action_button.pressed.connect(_interact_with_city_institution)
	bank_deposit_button = _make_button("DEPOSIT ALL", 196)
	bank_deposit_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bank_deposit_button.position = Vector2(12, 126)
	bank_deposit_button.size = Vector2(196, 44)
	bank_deposit_button.custom_minimum_size = Vector2(196, 44)
	layer.add_child(bank_deposit_button)
	bank_deposit_button.visible = false
	bank_deposit_button.pressed.connect(_bank_deposit_all)
	bank_withdraw_button = _make_button("WITHDRAW", 196)
	bank_withdraw_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bank_withdraw_button.position = Vector2(12, 176)
	bank_withdraw_button.size = Vector2(196, 44)
	bank_withdraw_button.custom_minimum_size = Vector2(196, 44)
	layer.add_child(bank_withdraw_button)
	bank_withdraw_button.visible = false
	bank_withdraw_button.pressed.connect(_bank_withdraw)
	race_start_button = _make_button("START RACE", 220)
	race_start_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	race_start_button.position = Vector2(12, 230)
	race_start_button.size = Vector2(220, 44)
	race_start_button.custom_minimum_size = Vector2(220, 44)
	layer.add_child(race_start_button)
	race_start_button.visible = false
	race_start_button.pressed.connect(_start_nearest_race)
	race_hud_label = Label.new()
	race_hud_label.position = Vector2(12, 280)
	race_hud_label.add_theme_font_size_override("font_size", 17)
	layer.add_child(race_hud_label)
	race_hud_label.visible = false
	collectible_action_button = _make_button("COLLECT TOKEN", 220)
	collectible_action_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	collectible_action_button.position = Vector2(12, 340)
	collectible_action_button.size = Vector2(220, 44)
	collectible_action_button.custom_minimum_size = Vector2(220, 44)
	layer.add_child(collectible_action_button)
	collectible_action_button.visible = false
	collectible_action_button.pressed.connect(_collect_nearest_token)
	business_action_button = _make_button("BUSINESS", 220)
	business_action_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	business_action_button.position = Vector2(12, 390)
	business_action_button.size = Vector2(220, 44)
	business_action_button.custom_minimum_size = Vector2(220, 44)
	layer.add_child(business_action_button)
	business_action_button.visible = false
	business_action_button.pressed.connect(_interact_with_business)
	business_upgrade_button = _make_button("BUSINESS UPGRADE", 220)
	business_upgrade_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	business_upgrade_button.position = Vector2(12, 440)
	business_upgrade_button.size = Vector2(220, 44)
	business_upgrade_button.custom_minimum_size = Vector2(220, 44)
	layer.add_child(business_upgrade_button)
	business_upgrade_button.visible = false
	business_upgrade_button.pressed.connect(_upgrade_nearest_business)
	facility_action_button = _make_button("CITY FACILITY", 220)
	facility_action_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	facility_action_button.position = Vector2(12, 500)
	facility_action_button.size = Vector2(220, 44)
	facility_action_button.custom_minimum_size = Vector2(220, 44)
	layer.add_child(facility_action_button)
	facility_action_button.visible = false
	facility_action_button.pressed.connect(_interact_with_city_facility)
	property_upgrade_button = _make_button("UPGRADE", 170)
	property_upgrade_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	property_upgrade_button.position = Vector2(-356, -670)
	property_upgrade_button.size = Vector2(170, 46)
	property_upgrade_button.custom_minimum_size = Vector2(170, 46)
	layer.add_child(property_upgrade_button)
	property_upgrade_button.visible = false
	property_upgrade_button.pressed.connect(_upgrade_nearest_property)
	npc_talk_button = _make_button("TALK", 150)
	npc_talk_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	npc_talk_button.position = Vector2(-356, -132)
	npc_talk_button.size = Vector2(150, 48)
	npc_talk_button.custom_minimum_size = Vector2(150, 48)
	layer.add_child(npc_talk_button)
	npc_talk_button.visible = false
	npc_talk_button.pressed.connect(_talk_to_nearest_pedestrian)
	home_rest_button = _make_button("REST / SAVE", 156)
	home_rest_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	home_rest_button.position = Vector2(-178, -394)
	home_rest_button.size = Vector2(156, 48)
	home_rest_button.custom_minimum_size = Vector2(156, 48)
	layer.add_child(home_rest_button)
	home_rest_button.visible = false
	home_rest_button.pressed.connect(_rest_at_home)
	on_foot_buttons = [move_joystick, run_button, jump_button]
	mission_label = Label.new()
	mission_label.text = "FREE ROAM  •  %s's Dhaka" % character_names[character_index]
	mission_label.position = Vector2(12, 38)
	mission_label.add_theme_font_size_override("font_size", 16)
	layer.add_child(mission_label)
	status_label = Label.new()
	status_label.text = "DHAKA VELOCITY  •  Walk to the red car and tap ENTER"
	status_label.position = Vector2(12, 12)
	status_label.add_theme_font_size_override("font_size", 17)
	layer.add_child(status_label)
	wallet_label = Label.new()
	wallet_label.text = _get_wallet_text()
	wallet_label.position = Vector2(12, 62)
	wallet_label.add_theme_font_size_override("font_size", 16)
	wallet_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32))
	layer.add_child(wallet_label)
	stamina_label = Label.new()
	stamina_label.text = "STAMINA  100%"
	stamina_label.position = Vector2(12, 86)
	stamina_label.add_theme_font_size_override("font_size", 15)
	stamina_label.add_theme_color_override("font_color", Color(0.48, 0.92, 0.68))
	layer.add_child(stamina_label)
	vehicle_status_label = Label.new()
	vehicle_status_label.text = "FUEL 100%  •  CONDITION 100%"
	vehicle_status_label.position = Vector2(12, 108)
	vehicle_status_label.size = Vector2(440, 26)
	vehicle_status_label.add_theme_font_size_override("font_size", 11)
	vehicle_status_label.add_theme_color_override("font_color", Color(0.62, 0.86, 1.0))
	layer.add_child(vehicle_status_label)
	world_clock_label = Label.new()
	world_clock_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	world_clock_label.position = Vector2(-194, 106)
	world_clock_label.size = Vector2(184, 28)
	world_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	world_clock_label.add_theme_font_size_override("font_size", 15)
	world_clock_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.62))
	layer.add_child(world_clock_label)
	_update_world_clock()
	# Separate on-screen camera zoom controls
	var zoom_controls := HBoxContainer.new()
	zoom_controls.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	zoom_controls.position = Vector2(-116, 52)
	zoom_controls.size = Vector2(108, 48)
	zoom_controls.add_theme_constant_override("separation", 6)
	layer.add_child(zoom_controls)
	var zoom_in_button := _make_button("+", 50)
	var zoom_out_button := _make_button("−", 50)
	zoom_in_button.custom_minimum_size = Vector2(50, 48)
	zoom_out_button.custom_minimum_size = Vector2(50, 48)
	zoom_controls.add_child(zoom_in_button)
	zoom_controls.add_child(zoom_out_button)
	zoom_in_button.pressed.connect(_zoom_in)
	zoom_out_button.pressed.connect(_zoom_out)
	camera_mode_button = _make_button("CAMERA: THIRD PERSON", 160)
	camera_mode_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	camera_mode_button.position = Vector2(-168, 148)
	camera_mode_button.size = Vector2(160, 42)
	camera_mode_button.custom_minimum_size = Vector2(160, 42)
	layer.add_child(camera_mode_button)
	camera_mode_button.pressed.connect(_toggle_camera_mode)
	_build_pause_menu(layer)
	_build_life_menu(layer)
	_build_phone_menu(layer)
	_build_main_menu(layer)
	_build_settings_panel(layer)
	_build_credits_panel(layer)



func _build_main_menu(layer: CanvasLayer) -> void:
	main_menu_backdrop = ColorRect.new()
	main_menu_backdrop.name = "MainMenuBackdrop"
	main_menu_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_menu_backdrop.color = Color(0.008, 0.016, 0.03, 0.96)
	main_menu_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	main_menu_backdrop.z_index = 80
	layer.add_child(main_menu_backdrop)

	main_menu_panel = PanelContainer.new()
	main_menu_panel.name = "MainMenuPanel"
	main_menu_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_menu_panel.offset_left = 26.0
	main_menu_panel.offset_top = 22.0
	main_menu_panel.offset_right = -26.0
	main_menu_panel.offset_bottom = -22.0
	main_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	main_menu_panel.z_index = 81
	var shell := StyleBoxFlat.new()
	shell.bg_color = Color(0.018, 0.035, 0.055, 0.97)
	shell.border_color = Color(0.20, 0.66, 0.78, 0.75)
	shell.set_border_width_all(1)
	shell.corner_radius_top_left = 12
	shell.corner_radius_top_right = 12
	shell.corner_radius_bottom_left = 12
	shell.corner_radius_bottom_right = 12
	main_menu_panel.add_theme_stylebox_override("panel", shell)
	layer.add_child(main_menu_panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 14)
	main_menu_panel.add_child(layout)
	var topbar := HBoxContainer.new()
	topbar.custom_minimum_size.y = 72
	layout.add_child(topbar)
	var brand := VBoxContainer.new()
	brand.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	topbar.add_child(brand)
	var title := Label.new()
	title.text = "DHAKA VELOCITY"
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	brand.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "AN OPEN-CITY STORY  •  DHAKA, YOUR WAY"
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.38, 0.76, 0.86))
	brand.add_child(subtitle)
	var version_label := Label.new()
	version_label.text = "ANDROID EDITION  /  STORY BUILD"
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version_label.add_theme_font_size_override("font_size", 12)
	version_label.add_theme_color_override("font_color", Color(0.60, 0.70, 0.78))
	topbar.add_child(version_label)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color(0.18, 0.43, 0.52, 0.75)
	layout.add_child(rule)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	layout.add_child(body)
	var navigation := PanelContainer.new()
	navigation.custom_minimum_size.x = 258
	var nav_style := StyleBoxFlat.new()
	nav_style.bg_color = Color(0.025, 0.055, 0.078, 0.96)
	nav_style.border_color = Color(0.13, 0.31, 0.39, 0.8)
	nav_style.set_border_width_all(1)
	nav_style.corner_radius_top_left = 8
	nav_style.corner_radius_top_right = 8
	nav_style.corner_radius_bottom_left = 8
	nav_style.corner_radius_bottom_right = 8
	navigation.add_theme_stylebox_override("panel", nav_style)
	body.add_child(navigation)
	var nav_content := VBoxContainer.new()
	nav_content.add_theme_constant_override("separation", 10)
	navigation.add_child(nav_content)
	var nav_heading := Label.new()
	nav_heading.text = "MAIN MENU"
	nav_heading.add_theme_font_size_override("font_size", 13)
	nav_heading.add_theme_color_override("font_color", Color(0.42, 0.78, 0.86))
	nav_content.add_child(nav_heading)
	var start_button := _make_button("CONTINUE / FREE ROAM", 230)
	start_button.custom_minimum_size.y = 52
	nav_content.add_child(start_button)
	start_button.pressed.connect(_start_game_from_main_menu)
	var mission_button := _make_button("MISSION MODE", 230)
	mission_button.custom_minimum_size.y = 56
	nav_content.add_child(mission_button)
	mission_button.pressed.connect(_open_main_menu_missions)
	var garage_button := _make_button("GARAGE & VEHICLES", 230)
	garage_button.custom_minimum_size.y = 46
	nav_content.add_child(garage_button)
	garage_button.pressed.connect(_open_main_menu_garage)
	var map_button := _make_button("CITY MAP & PHONE", 230)
	map_button.custom_minimum_size.y = 46
	nav_content.add_child(map_button)
	map_button.pressed.connect(_open_main_menu_city_map)
	var stats_button := _make_button("WORLD & PLAYER STATS", 230)
	stats_button.custom_minimum_size.y = 46
	nav_content.add_child(stats_button)
	stats_button.pressed.connect(_open_main_menu_stats)
	var settings_button := _make_button("SETTINGS", 230)
	settings_button.custom_minimum_size.y = 46
	nav_content.add_child(settings_button)
	settings_button.pressed.connect(_open_main_menu_settings)
	var credits_button := _make_button("CREDITS", 230)
	credits_button.custom_minimum_size.y = 42
	nav_content.add_child(credits_button)
	credits_button.pressed.connect(_show_game_credits)
	var exit_button := _make_button("EXIT GAME", 230)
	exit_button.custom_minimum_size.y = 42
	nav_content.add_child(exit_button)
	exit_button.pressed.connect(func() -> void: get_tree().quit())
	var nav_spacer := Control.new()
	nav_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	nav_content.add_child(nav_spacer)
	var footer := Label.new()
	footer.text = "DHAKA VELOCITY  •  STORY BUILD"
	footer.add_theme_font_size_override("font_size", 10)
	footer.add_theme_color_override("font_color", Color(0.43, 0.56, 0.64))
	nav_content.add_child(footer)

	var hero := PanelContainer.new()
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hero_style := StyleBoxFlat.new()
	hero_style.bg_color = Color(0.035, 0.085, 0.12, 0.92)
	hero_style.border_color = Color(0.19, 0.48, 0.58, 0.72)
	hero_style.set_border_width_all(1)
	hero_style.corner_radius_top_left = 10
	hero_style.corner_radius_top_right = 10
	hero_style.corner_radius_bottom_left = 10
	hero_style.corner_radius_bottom_right = 10
	hero.add_theme_stylebox_override("panel", hero_style)
	body.add_child(hero)
	var hero_content := VBoxContainer.new()
	hero_content.add_theme_constant_override("separation", 16)
	hero.add_child(hero_content)
	var hero_tag := Label.new()
	hero_tag.text = "WELCOME BACK TO THE CITY"
	hero_tag.add_theme_font_size_override("font_size", 14)
	hero_tag.add_theme_color_override("font_color", Color(0.42, 0.82, 0.91))
	hero_content.add_child(hero_tag)
	var hero_title := Label.new()
	hero_title.text = "YOUR CITY.\nYOUR STORY."
	hero_title.add_theme_font_size_override("font_size", 42)
	hero_title.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	hero_content.add_child(hero_title)
	var hero_copy := Label.new()
	hero_copy.text = "Explore the streets of Dhaka, build your name and follow three connected personal stories."
	hero_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_copy.custom_minimum_size.y = 48
	hero_copy.add_theme_font_size_override("font_size", 16)
	hero_copy.add_theme_color_override("font_color", Color(0.69, 0.79, 0.85))
	hero_content.add_child(hero_copy)
	var feature_row := HBoxContainer.new()
	feature_row.add_theme_constant_override("separation", 12)
	feature_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_content.add_child(feature_row)
	var feature_specs := [["03", "PROTAGONISTS"], ["36", "STORY CHAPTERS"], ["01", "CONNECTED CITY"]]
	for spec in feature_specs:
		var feature := PanelContainer.new()
		feature.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var feature_style := StyleBoxFlat.new()
		feature_style.bg_color = Color(0.08, 0.25, 0.32, 0.78)
		feature_style.border_color = Color(0.18, 0.52, 0.62, 0.8)
		feature_style.set_border_width_all(1)
		feature_style.corner_radius_top_left = 8
		feature_style.corner_radius_top_right = 8
		feature_style.corner_radius_bottom_left = 8
		feature_style.corner_radius_bottom_right = 8
		feature.add_theme_stylebox_override("panel", feature_style)
		feature_row.add_child(feature)
		var feature_content := VBoxContainer.new()
		feature_content.alignment = BoxContainer.ALIGNMENT_CENTER
		feature.add_child(feature_content)
		var number := Label.new()
		number.text = String(spec[0])
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.add_theme_font_size_override("font_size", 34)
		number.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
		feature_content.add_child(number)
		var caption := Label.new()
		caption.text = String(spec[1])
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", 11)
		caption.add_theme_color_override("font_color", Color(0.72, 0.84, 0.90))
		feature_content.add_child(caption)
	var selected_story := Label.new()
	selected_story.text = "CURRENT STORY  •  %s  •  %d / 12 CHAPTERS" % [character_names[character_index], character_mission_completed[character_index]]
	selected_story.add_theme_font_size_override("font_size", 15)
	selected_story.add_theme_color_override("font_color", Color(0.91, 0.78, 0.42))
	hero_content.add_child(selected_story)
	var mission_cta := _make_button("OPEN MISSION MODE  →", 280)
	mission_cta.custom_minimum_size = Vector2(280, 54)
	mission_cta.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	hero_content.add_child(mission_cta)
	mission_cta.pressed.connect(_open_main_menu_missions)
	var hint := Label.new()
	hint.text = "Each protagonist keeps separate story progress."
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.50, 0.65, 0.72))
	hero_content.add_child(hint)
	_build_mission_select_panel(layer)
	get_tree().paused = true


func _build_mission_select_panel(layer: CanvasLayer) -> void:
	mission_chapter_buttons.clear()
	mission_progress_labels.clear()
	mission_portrait_viewports.clear()
	mission_select_panel = PanelContainer.new()
	mission_select_panel.name = "MissionModePanel"
	mission_select_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mission_select_panel.offset_left = 26.0
	mission_select_panel.offset_top = 22.0
	mission_select_panel.offset_right = -26.0
	mission_select_panel.offset_bottom = -22.0
	mission_select_panel.visible = false
	mission_select_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	mission_select_panel.z_index = 90
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.012, 0.026, 0.043, 0.99)
	panel_style.border_color = Color(0.20, 0.66, 0.78, 0.85)
	panel_style.set_border_width_all(1)
	panel_style.corner_radius_top_left = 12
	panel_style.corner_radius_top_right = 12
	panel_style.corner_radius_bottom_left = 12
	panel_style.corner_radius_bottom_right = 12
	mission_select_panel.add_theme_stylebox_override("panel", panel_style)
	layer.add_child(mission_select_panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	mission_select_panel.add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	var heading_box := VBoxContainer.new()
	heading_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading_box)
	var heading := Label.new()
	heading.text = "MISSION MODE"
	heading.add_theme_font_size_override("font_size", 30)
	heading.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	heading_box.add_child(heading)
	var subheading := Label.new()
	subheading.text = "CHOOSE A PROTAGONIST  •  SELECT AN AVAILABLE STORY CHAPTER"
	subheading.add_theme_font_size_override("font_size", 11)
	subheading.add_theme_color_override("font_color", Color(0.43, 0.78, 0.87))
	heading_box.add_child(subheading)
	var back_button := _make_button("BACK", 110)
	back_button.custom_minimum_size = Vector2(110, 44)
	header.add_child(back_button)
	back_button.pressed.connect(_close_mission_select_panel)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color(0.16, 0.43, 0.52, 0.8)
	page.add_child(rule)
	var cards_scroll := ScrollContainer.new()
	cards_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.add_child(cards_scroll)
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards_scroll.add_child(cards)
	var portrait_colors := [Color(0.18, 0.40, 0.54), Color(0.47, 0.28, 0.20), Color(0.30, 0.34, 0.48)]
	var portrait_accents := [Color(0.35, 0.82, 0.91), Color(0.96, 0.63, 0.32), Color(0.72, 0.72, 0.96)]
	for character_id in range(3):
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(300, 0)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_style := StyleBoxFlat.new()
		card_style.bg_color = Color(0.035, 0.065, 0.086, 0.98)
		card_style.border_color = portrait_accents[character_id]
		card_style.set_border_width_all(1)
		card_style.corner_radius_top_left = 9
		card_style.corner_radius_top_right = 9
		card_style.corner_radius_bottom_left = 9
		card_style.corner_radius_bottom_right = 9
		card.add_theme_stylebox_override("panel", card_style)
		cards.add_child(card)
		var card_content := VBoxContainer.new()
		card_content.add_theme_constant_override("separation", 8)
		card.add_child(card_content)
		var portrait := PanelContainer.new()
		portrait.custom_minimum_size.y = 145
		var portrait_style := StyleBoxFlat.new()
		portrait_style.bg_color = portrait_colors[character_id]
		portrait_style.border_color = portrait_accents[character_id]
		portrait_style.set_border_width_all(1)
		portrait_style.corner_radius_top_left = 7
		portrait_style.corner_radius_top_right = 7
		portrait_style.corner_radius_bottom_left = 7
		portrait_style.corner_radius_bottom_right = 7
		portrait.add_theme_stylebox_override("panel", portrait_style)
		card_content.add_child(portrait)
		portrait.add_child(_build_character_portrait(character_id, portrait_colors[character_id], portrait_accents[character_id]))
		var character_title := Label.new()
		character_title.text = character_names[character_id]
		character_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		character_title.add_theme_font_size_override("font_size", 21)
		character_title.add_theme_color_override("font_color", portrait_accents[character_id])
		card_content.add_child(character_title)
		var arc_title := Label.new()
		arc_title.text = StoryDirector.get_arc_name(character_id)
		arc_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		arc_title.add_theme_font_size_override("font_size", 12)
		arc_title.add_theme_color_override("font_color", Color(0.68, 0.79, 0.85))
		card_content.add_child(arc_title)
		var progress := Label.new()
		progress.text = "STORY PROGRESS  •  %d / 12" % character_mission_completed[character_id]
		progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		progress.add_theme_font_size_override("font_size", 11)
		progress.add_theme_color_override("font_color", Color(0.88, 0.78, 0.48))
		card_content.add_child(progress)
		mission_progress_labels.append(progress)
		var missions: Array[Dictionary] = StoryDirector.get_missions(character_id, character_home_positions[character_id])
		missions.append_array(StoryDirector.get_bonus_missions(character_id, character_home_positions[character_id]))
		missions.append_array(StoryDirector.get_major_operation_missions(character_id))
		if character_id == 0 and StoryDirector.can_unlock_shared_finale(character_mission_completed):
			missions.append_array(StoryDirector.get_shared_finale(character_home_positions[character_id]))
		for mission_id in range(missions.size()):
			var mission: Dictionary = missions[mission_id]
			var state_text := "AVAILABLE"
			if mission_id < character_mission_completed[character_id]:
				state_text = "COMPLETED"
			elif mission_id > character_mission_steps[character_id]:
				state_text = "LOCKED"
			elif character_mission_active[character_id]:
				state_text = "IN PROGRESS"
			var chapter_button := _make_button("CHAPTER %d  •  %s\n%s" % [int(mission["chapter"]), String(mission["title"]), state_text], 270)
			chapter_button.name = "MissionChapter_%d_%d" % [character_id, mission_id]
			mission_chapter_buttons.append(chapter_button)
			chapter_button.custom_minimum_size = Vector2(270, 62)
			chapter_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card_content.add_child(chapter_button)
			chapter_button.disabled = mission_id != character_mission_steps[character_id]
			chapter_button.pressed.connect(_launch_story_mission.bind(character_id, mission_id))
		var card_spacer := Control.new()
		card_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_content.add_child(card_spacer)
	var footer := Label.new()
	footer.text = "36 PERSONAL STORY CHAPTERS  •  3 PROTAGONISTS  •  COMPLETE ALL ARCS TO UNLOCK THE SHARED FINALE"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", Color(0.54, 0.70, 0.77))
	page.add_child(footer)


func _build_character_portrait(index: int, background_color: Color, accent_color: Color) -> Control:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.custom_minimum_size = Vector2(270, 145)
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.name = "CharacterPortraitViewport_%d" % index
	viewport.size = Vector2i(540, 290)
	viewport.own_world_3d = true
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	container.add_child(viewport)
	mission_portrait_viewports.append(viewport)

	var stage := Node3D.new()
	stage.name = "PortraitStage"
	viewport.add_child(stage)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = background_color.darkened(0.42)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.78, 0.86)
	environment.ambient_light_energy = 0.92
	world.environment = environment
	stage.add_child(world)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-32.0, 24.0, 0.0)
	key_light.light_energy = 1.35
	key_light.shadow_enabled = false
	stage.add_child(key_light)
	var rim_light := DirectionalLight3D.new()
	rim_light.rotation_degrees = Vector3(-12.0, -145.0, 0.0)
	rim_light.light_color = accent_color
	rim_light.light_energy = 0.62
	rim_light.shadow_enabled = false
	stage.add_child(rim_light)

	var portrait_camera := Camera3D.new()
	portrait_camera.position = Vector3(0.0, 1.24, 3.55)
	portrait_camera.fov = 38.0
	stage.add_child(portrait_camera)
	# The portrait viewport is attached after this setup, so derive the fixed pitch without look_at().
	portrait_camera.rotation.x = atan2(0.24, 3.55)
	portrait_camera.current = true

	var character_model := _load_protagonist_model(index)
	if character_model != null:
		character_model.name = "Portrait_" + character_names[index]
		character_model.rotation.y = PI
		stage.add_child(character_model)
	return container


func _refresh_mission_select_panel() -> void:
	if mission_progress_labels.size() != 3 or mission_chapter_buttons.size() != 27:
		return
	for character_id in range(3):
		mission_progress_labels[character_id].text = "STORY PROGRESS  •  %d / 9" % character_mission_completed[character_id]
		var missions: Array[Dictionary] = StoryDirector.get_missions(character_id, character_home_positions[character_id])
		missions.append_array(StoryDirector.get_bonus_missions(character_id, character_home_positions[character_id]))
		for mission_id in range(9):
			var mission: Dictionary = missions[mission_id]
			var state_text := "AVAILABLE"
			if mission_id < character_mission_completed[character_id]:
				state_text = "COMPLETED"
			elif mission_id > character_mission_steps[character_id]:
				state_text = "LOCKED"
			elif character_mission_active[character_id]:
				state_text = "IN PROGRESS"
			var chapter_button := mission_chapter_buttons[character_id * 6 + mission_id]
			chapter_button.text = "CHAPTER %d  •  %s\n%s" % [mission_id + 1, String(mission["title"]), state_text]
			chapter_button.disabled = mission_id != character_mission_steps[character_id]
	for portrait_viewport in mission_portrait_viewports:
		portrait_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _close_mission_select_panel() -> void:
	if is_instance_valid(mission_select_panel):
		mission_select_panel.visible = false
	if mission_select_return_to_pause:
		mission_select_return_to_pause = false
		if is_instance_valid(pause_menu_panel):
			pause_menu_panel.visible = true
		if is_instance_valid(pause_menu_backdrop):
			pause_menu_backdrop.visible = true
		get_tree().paused = true
	else:
		if is_instance_valid(main_menu_panel):
			main_menu_panel.visible = true
		if is_instance_valid(main_menu_backdrop):
			main_menu_backdrop.visible = true
		get_tree().paused = true


func _open_mission_mode_from_pause() -> void:
	mission_select_return_to_pause = true
	if is_instance_valid(pause_menu_panel):
		pause_menu_panel.visible = false
	if is_instance_valid(pause_menu_backdrop):
		pause_menu_backdrop.visible = false
	if is_instance_valid(mission_select_panel):
		mission_select_panel.visible = true
	_refresh_mission_select_panel()


func _select_story_character(index: int) -> bool:
	if index < 0 or index >= character_names.size() or driving:
		if driving and is_instance_valid(status_label):
			status_label.text = "EXIT YOUR VEHICLE BEFORE SWITCHING STORY CHARACTERS"
		return false
	if index == character_index:
		return true
	if is_instance_valid(player):
		character_world_positions[character_index] = player.global_position
	character_cash[character_index] = cash_balance
	character_index = index
	cash_balance = character_cash[character_index]
	if is_instance_valid(player):
		player.global_position = character_world_positions[character_index]
		player.velocity = Vector3.ZERO
	for visual_index in range(character_visuals.size()):
		if is_instance_valid(character_visuals[visual_index]):
			character_visuals[visual_index].visible = visual_index == character_index and not first_person_mode
	if is_instance_valid(character_button):
		character_button.text = "CHAR: " + character_names[character_index]
	_refresh_wallet()
	_update_life_menu()
	return true


func _launch_story_mission(character_id: int, mission_id: int) -> void:
	if mission_id != character_mission_steps[character_id]:
		return
	if not _select_story_character(character_id):
		return
	if side_job_active:
		status_label.text = "FINISH OR CANCEL YOUR SIDE JOB BEFORE STARTING A STORY CHAPTER"
		return
	if is_instance_valid(mission_select_panel):
		mission_select_panel.visible = false
	if is_instance_valid(main_menu_panel):
		main_menu_panel.visible = false
	if is_instance_valid(main_menu_backdrop):
		main_menu_backdrop.visible = false
	if is_instance_valid(pause_menu_panel):
		pause_menu_panel.visible = false
	if is_instance_valid(pause_menu_backdrop):
		pause_menu_backdrop.visible = false
	get_tree().paused = false
	_update_control_visibility()
	if not character_mission_active[character_id]:
		_toggle_personal_mission()
	else:
		var mission: Dictionary = _get_personal_missions(character_id)[mission_id]
		character_mission_route_stage[character_id] = 0
		character_mission_time_remaining[character_id] = float(mission.get("time_limit", 0.0))
		var target: Vector3 = mission["route_points"][0] if mission.has("route_points") else mission["target"]
		personal_mission_marker.global_position = Vector3(target.x, 0.18, target.z)
		personal_mission_marker.visible = true
		_start_cinematic_story_sequence(mission)
		status_label.text = "CHAPTER %d  •  %s" % [mission_id + 1, mission["title"]]
	_save_game_settings()


func _start_game_from_main_menu() -> void:
	if is_instance_valid(main_menu_panel):
		main_menu_panel.visible = false
	if is_instance_valid(main_menu_backdrop):
		main_menu_backdrop.visible = false
	if is_instance_valid(mission_select_panel):
		mission_select_panel.visible = false
	if is_instance_valid(pause_menu_panel):
		pause_menu_panel.visible = false
	if is_instance_valid(pause_menu_backdrop):
		pause_menu_backdrop.visible = false
	get_tree().paused = false
	_update_control_visibility()
	if is_instance_valid(status_label):
		status_label.text = "DHAKA VELOCITY  •  Welcome to the city"


func _open_main_menu_missions() -> void:
	if is_instance_valid(main_menu_panel):
		main_menu_panel.visible = false
	if is_instance_valid(mission_select_panel):
		mission_select_panel.visible = true
	for portrait in mission_portrait_viewports:
		if is_instance_valid(portrait):
			portrait.render_target_update_mode = SubViewport.UPDATE_ONCE
	mission_select_return_to_pause = false
	_refresh_mission_select_panel()
	get_tree().paused = true


func _open_main_menu_garage() -> void:
	_start_game_from_main_menu()
	if is_instance_valid(garage_scroll):
		garage_scroll.visible = true
		garage_scroll.scroll_vertical = 0
	if is_instance_valid(status_label):
		status_label.text = "GARAGE  •  Vehicle paint, rims, upgrades and character controls are on the left"


func _open_main_menu_settings() -> void:
	_start_game_from_main_menu()
	_show_settings_panel(false)


func _open_main_menu_city_map() -> void:
	_start_game_from_main_menu()
	_toggle_phone_menu()


func _open_main_menu_stats() -> void:
	_start_game_from_main_menu()
	if is_instance_valid(life_menu_panel):
		life_menu_panel.visible = true
		_update_life_menu()


func _show_game_credits() -> void:
	if is_instance_valid(credits_panel):
		credits_panel.visible = true
		credits_return_to_main = is_instance_valid(main_menu_panel) and main_menu_panel.visible
		if is_instance_valid(main_menu_backdrop):
			main_menu_backdrop.visible = credits_return_to_main
	if is_instance_valid(status_label):
		status_label.text = "CREDITS  •  Dhaka Velocity"


func _build_settings_panel(layer: CanvasLayer) -> void:
	settings_panel = PanelContainer.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(-180, -260)
	settings_panel.size = Vector2(360, 520)
	settings_panel.custom_minimum_size = Vector2(360, 520)
	settings_panel.z_index = 60
	settings_panel.visible = false
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(settings_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	settings_panel.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)
	var heading := Label.new()
	heading.text = "GAME SETTINGS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 25)
	content.add_child(heading)
	var graphics_caption := Label.new()
	graphics_caption.text = "GRAPHICS QUALITY"
	graphics_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(graphics_caption)
	settings_graphics_button = _make_button("GRAPHICS: ULTRA", 300)
	content.add_child(settings_graphics_button)
	settings_graphics_button.pressed.connect(_cycle_graphics_quality)
	var audio_caption := Label.new()
	audio_caption.text = "MASTER AUDIO VOLUME"
	audio_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(audio_caption)
	master_volume_label = Label.new()
	master_volume_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(master_volume_label)
	var volume_slider := HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.05
	volume_slider.value = master_volume_linear
	volume_slider.custom_minimum_size = Vector2(280, 36)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(volume_slider)
	volume_slider.value_changed.connect(_on_master_volume_changed)
	var controls_caption := Label.new()
	controls_caption.text = "DRIVING & CAMERA"
	controls_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(controls_caption)
	settings_steering_button = _make_button("STEERING: BUTTONS", 300)
	content.add_child(settings_steering_button)
	settings_steering_button.pressed.connect(_toggle_steering_mode)
	settings_camera_button = _make_button("CAMERA: THIRD PERSON", 300)
	content.add_child(settings_camera_button)
	settings_camera_button.pressed.connect(_toggle_camera_mode)
	var note := Label.new()
	note.text = "Camera view can only be changed while on foot. Settings are saved when you close this page."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(note)
	var close_button := _make_button("SAVE & CLOSE", 300)
	content.add_child(close_button)
	close_button.pressed.connect(_close_settings_panel)
	_update_settings_panel_labels()


func _show_settings_panel(return_to_pause: bool) -> void:
	if not is_instance_valid(settings_panel):
		return
	settings_return_to_pause = return_to_pause
	if return_to_pause and is_instance_valid(pause_menu_panel):
		pause_menu_panel.visible = false
		if is_instance_valid(pause_menu_backdrop):
			pause_menu_backdrop.visible = false
	settings_panel.visible = true
	get_tree().paused = true
	_update_settings_panel_labels()


func _close_settings_panel() -> void:
	if not is_instance_valid(settings_panel):
		return
	settings_panel.visible = false
	_save_game_settings()
	if settings_return_to_pause and is_instance_valid(pause_menu_panel):
		pause_menu_panel.visible = true
		if is_instance_valid(pause_menu_backdrop):
			pause_menu_backdrop.visible = true
		get_tree().paused = true
	else:
		get_tree().paused = false
	if is_instance_valid(status_label):
		status_label.text = "SETTINGS SAVED"


func _update_settings_panel_labels() -> void:
	if is_instance_valid(settings_graphics_button):
		settings_graphics_button.text = "GRAPHICS: " + ["STANDARD", "HIGH", "ULTRA"][graphics_quality]
	if is_instance_valid(settings_steering_button):
		settings_steering_button.text = "STEERING: " + ("WHEEL" if steering_mode == 1 else "BUTTONS")
	if is_instance_valid(settings_camera_button):
		settings_camera_button.text = "CAMERA: " + ("FIRST PERSON" if first_person_mode else "THIRD PERSON")
	if is_instance_valid(master_volume_label):
		master_volume_label.text = "%d%%" % int(round(master_volume_linear * 100.0))


func _on_master_volume_changed(value: float) -> void:
	master_volume_linear = clampf(value, 0.0, 1.0)
	_apply_master_volume()
	_update_settings_panel_labels()


func _apply_master_volume() -> void:
	var master_bus := AudioServer.get_bus_index("Master")
	if master_bus >= 0:
		AudioServer.set_bus_volume_linear(master_bus, master_volume_linear)


func _build_credits_panel(layer: CanvasLayer) -> void:
	credits_panel = PanelContainer.new()
	credits_panel.name = "CreditsPanel"
	credits_panel.set_anchors_preset(Control.PRESET_CENTER)
	credits_panel.position = Vector2(-180, -245)
	credits_panel.size = Vector2(360, 490)
	credits_panel.custom_minimum_size = Vector2(360, 490)
	credits_panel.z_index = 85
	credits_panel.visible = false
	credits_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(credits_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	credits_panel.add_child(content)
	var heading := Label.new()
	heading.text = "DHAKA VELOCITY"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 26)
	content.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll)
	var details := Label.new()
	details.text = """AN INDEPENDENT OPEN-CITY DRIVING PROJECT

Game design & implementation
Dhaka Velocity project team

Engine
Godot Engine 4.4.1

Project direction
A mobile-first driving experience inspired by the energy and streets of Dhaka.

Thank you for playing and helping test the project."""
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(details)
	var close_button := _make_button("BACK", 300)
	content.add_child(close_button)
	close_button.pressed.connect(_close_credits_panel)


func _close_credits_panel() -> void:
	if is_instance_valid(credits_panel):
		credits_panel.visible = false
	if credits_return_to_main:
		if is_instance_valid(main_menu_panel):
			main_menu_panel.visible = true
		if is_instance_valid(main_menu_backdrop):
			main_menu_backdrop.visible = true
		get_tree().paused = true


func _build_pause_menu(layer: CanvasLayer) -> void:
	var pause_button := _make_button("Ⅱ  PAUSE", 112)
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.position = Vector2(-126, 8)
	pause_button.size = Vector2(118, 42)
	pause_button.custom_minimum_size = Vector2(118, 42)
	layer.add_child(pause_button)
	pause_button.pressed.connect(_toggle_pause_menu)

	pause_menu_backdrop = ColorRect.new()
	pause_menu_backdrop.name = "PauseMenuBackdrop"
	pause_menu_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu_backdrop.color = Color(0.004, 0.012, 0.024, 0.84)
	pause_menu_backdrop.visible = false
	pause_menu_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_menu_backdrop.z_index = 50
	layer.add_child(pause_menu_backdrop)
	pause_menu_panel = PanelContainer.new()
	pause_menu_panel.name = "PauseMenuPanel"
	pause_menu_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_menu_panel.offset_left = 28.0
	pause_menu_panel.offset_top = 24.0
	pause_menu_panel.offset_right = -28.0
	pause_menu_panel.offset_bottom = -24.0
	pause_menu_panel.visible = false
	pause_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_menu_panel.z_index = 51
	var pause_style := StyleBoxFlat.new()
	pause_style.bg_color = Color(0.018, 0.035, 0.055, 0.98)
	pause_style.border_color = Color(0.22, 0.62, 0.74, 0.78)
	pause_style.set_border_width_all(1)
	pause_style.corner_radius_top_left = 10
	pause_style.corner_radius_top_right = 10
	pause_style.corner_radius_bottom_left = 10
	pause_style.corner_radius_bottom_right = 10
	pause_menu_panel.add_theme_stylebox_override("panel", pause_style)
	layer.add_child(pause_menu_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	pause_menu_panel.add_child(layout)
	var header := HBoxContainer.new()
	layout.add_child(header)
	var heading_box := VBoxContainer.new()
	heading_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading_box)
	var title := Label.new()
	title.text = "GAME PAUSED"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0))
	heading_box.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "DHAKA VELOCITY  /  GAME MENU"
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", Color(0.42, 0.76, 0.85))
	heading_box.add_child(subtitle)
	var resume_button := _make_button("RESUME", 150)
	resume_button.custom_minimum_size = Vector2(150, 46)
	header.add_child(resume_button)
	resume_button.pressed.connect(_toggle_pause_menu)
	var rule := ColorRect.new()
	rule.custom_minimum_size.y = 1
	rule.color = Color(0.16, 0.42, 0.52, 0.8)
	layout.add_child(rule)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	layout.add_child(body)
	var navigation := PanelContainer.new()
	navigation.custom_minimum_size.x = 260
	var nav_style := StyleBoxFlat.new()
	nav_style.bg_color = Color(0.025, 0.055, 0.078, 0.98)
	nav_style.border_color = Color(0.14, 0.34, 0.42, 0.8)
	nav_style.set_border_width_all(1)
	nav_style.corner_radius_top_left = 8
	nav_style.corner_radius_top_right = 8
	nav_style.corner_radius_bottom_left = 8
	nav_style.corner_radius_bottom_right = 8
	navigation.add_theme_stylebox_override("panel", nav_style)
	body.add_child(navigation)
	var menu_content := VBoxContainer.new()
	menu_content.add_theme_constant_override("separation", 9)
	navigation.add_child(menu_content)
	var menu_label := Label.new()
	menu_label.text = "QUICK ACCESS"
	menu_label.add_theme_font_size_override("font_size", 12)
	menu_label.add_theme_color_override("font_color", Color(0.45, 0.78, 0.86))
	menu_content.add_child(menu_label)
	var mission_button := _make_button("MISSION MODE", 230)
	mission_button.custom_minimum_size.y = 48
	menu_content.add_child(mission_button)
	mission_button.pressed.connect(_open_mission_mode_from_pause)
	var save_button := _make_button("SAVE PROGRESS", 230)
	save_button.custom_minimum_size.y = 44
	menu_content.add_child(save_button)
	save_button.pressed.connect(_manual_save_game)
	var settings_button := _make_button("SETTINGS", 230)
	settings_button.custom_minimum_size.y = 44
	menu_content.add_child(settings_button)
	settings_button.pressed.connect(func() -> void: _show_settings_panel(true))
	var stats_button := _make_button("WORLD & PLAYER STATS", 230)
	stats_button.custom_minimum_size.y = 44
	menu_content.add_child(stats_button)
	stats_button.pressed.connect(func() -> void:
		if is_instance_valid(life_menu_panel):
			life_menu_panel.visible = true
			_update_life_menu()
	)
	var phone_button := _make_button("CITY PHONE & SERVICES", 230)
	phone_button.custom_minimum_size.y = 44
	menu_content.add_child(phone_button)
	phone_button.pressed.connect(_toggle_phone_menu)
	var main_menu_button := _make_button("RETURN TO MAIN MENU", 230)
	main_menu_button.custom_minimum_size.y = 44
	menu_content.add_child(main_menu_button)
	main_menu_button.pressed.connect(_return_to_main_menu_from_pause)
	var nav_spacer := Control.new()
	nav_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_content.add_child(nav_spacer)
	var close_button := _make_button("CLOSE MENU", 230)
	close_button.custom_minimum_size.y = 42
	menu_content.add_child(close_button)
	close_button.pressed.connect(_toggle_pause_menu)
	var options_scroll := ScrollContainer.new()
	options_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(options_scroll)
	var options := VBoxContainer.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_theme_constant_override("separation", 9)
	options_scroll.add_child(options)
	var options_heading := Label.new()
	options_heading.text = "WORLD & GAME OPTIONS"
	options_heading.add_theme_font_size_override("font_size", 17)
	options_heading.add_theme_color_override("font_color", Color(0.90, 0.95, 0.98))
	options.add_child(options_heading)
	cheat_codes_button = _make_button("CHEAT CODES: OFF", 300)
	options.add_child(cheat_codes_button)
	cheat_codes_button.pressed.connect(_toggle_cheat_codes)
	var cheat_info := Label.new()
	cheat_info.text = "Allow or block cheat-code use in Story Mode."
	cheat_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cheat_info.add_theme_color_override("font_color", Color(0.63, 0.74, 0.80))
	options.add_child(cheat_info)
	cheat_code_input = LineEdit.new()
	cheat_code_input.placeholder_text = "MONEY / REFILL / NITRO / DAY / NIGHT"
	cheat_code_input.max_length = 24
	cheat_code_input.custom_minimum_size.y = 42
	options.add_child(cheat_code_input)
	var apply_cheat_button := _make_button("APPLY CHEAT CODE", 280)
	options.add_child(apply_cheat_button)
	apply_cheat_button.pressed.connect(_apply_cheat_code)
	cheat_code_input.text_submitted.connect(func(_value: String) -> void: _apply_cheat_code())
	day_night_button = _make_button("SKIP TO NIGHT", 280)
	options.add_child(day_night_button)
	day_night_button.pressed.connect(_toggle_day_night)
	graphics_quality_button = _make_button("GRAPHICS: ULTRA", 280)
	options.add_child(graphics_quality_button)
	graphics_quality_button.pressed.connect(_cycle_graphics_quality)
	_update_cheat_codes_button()
	_update_graphics_quality_button()


func _return_to_main_menu_from_pause() -> void:
	_save_game_settings()
	if is_instance_valid(pause_menu_panel):
		pause_menu_panel.visible = false
	if is_instance_valid(pause_menu_backdrop):
		pause_menu_backdrop.visible = false
	if is_instance_valid(mission_select_panel):
		mission_select_panel.visible = false
	if is_instance_valid(main_menu_backdrop):
		main_menu_backdrop.visible = true
	if is_instance_valid(main_menu_panel):
		main_menu_panel.visible = true
	get_tree().paused = true


func _build_phone_menu(layer: CanvasLayer) -> void:
	var phone_button := _make_button("PHONE", 104)
	phone_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	phone_button.position = Vector2(12, 160)
	phone_button.size = Vector2(104, 42)
	phone_button.custom_minimum_size = Vector2(104, 42)
	layer.add_child(phone_button)
	phone_button.pressed.connect(_toggle_phone_menu)

	phone_menu_panel = PanelContainer.new()
	phone_menu_panel.set_anchors_preset(Control.PRESET_CENTER)
	phone_menu_panel.position = Vector2(-165, -240)
	phone_menu_panel.size = Vector2(330, 480)
	phone_menu_panel.custom_minimum_size = Vector2(330, 480)
	phone_menu_panel.z_index = 60
	phone_menu_panel.visible = false
	phone_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(phone_menu_panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	phone_menu_panel.add_child(content)
	var heading := Label.new()
	heading.text = "DHAKA PHONE  •  CONTACTS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 20)
	content.add_child(heading)
	var note := Label.new()
	note.text = "Choose a contact or dial manually. Cheats must be ON."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	content.add_child(note)
	phone_number_input = LineEdit.new()
	phone_number_input.placeholder_text = "Enter phone number"
	phone_number_input.max_length = 18
	phone_number_input.custom_minimum_size.y = 38
	phone_number_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(phone_number_input)
	var keypad := GridContainer.new()
	keypad.columns = 3
	keypad.add_theme_constant_override("h_separation", 6)
	keypad.add_theme_constant_override("v_separation", 4)
	content.add_child(keypad)
	for digit in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "*", "0", "#"]:
		var key := _make_button(digit, 88)
		key.custom_minimum_size = Vector2(88, 34)
		key.add_theme_font_size_override("font_size", 15)
		keypad.add_child(key)
		key.pressed.connect(_phone_add_digit.bind(digit))
	var contact_scroll := ScrollContainer.new()
	contact_scroll.custom_minimum_size = Vector2(0, 94)
	contact_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contact_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(contact_scroll)
	var contact_grid := GridContainer.new()
	contact_grid.columns = 2
	contact_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contact_grid.add_theme_constant_override("h_separation", 5)
	contact_grid.add_theme_constant_override("v_separation", 4)
	contact_scroll.add_child(contact_grid)
	var phone_contacts: Array[Dictionary] = [
		{"label": "MONEY  •  666-3969", "number": "1-999-666-3969"},
		{"label": "REFILL  •  733-4555", "number": "1-999-733-4555"},
		{"label": "NITRO  •  648-7669", "number": "1-999-648-7669"},
		{"label": "DAY  •  329-0001", "number": "1-999-329-0001"},
		{"label": "NIGHT  •  466-8444", "number": "1-999-466-8444"},
		{"label": "FIX CAR  •  349-2277", "number": "1-999-349-2277"},
		{"label": "FLIP CAR  •  354-7227", "number": "1-999-354-7227"}
	]
	for contact in phone_contacts:
		var contact_button := _make_button(String(contact["label"]), 148)
		contact_button.custom_minimum_size = Vector2(148, 34)
		contact_button.add_theme_font_size_override("font_size", 11)
		contact_grid.add_child(contact_button)
		contact_button.pressed.connect(_select_phone_contact.bind(String(contact["number"])))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	var clear_button := _make_button("CLEAR", 100)
	var call_button := _make_button("CALL", 100)
	var close_button := _make_button("CLOSE", 100)
	actions.add_child(clear_button)
	actions.add_child(call_button)
	actions.add_child(close_button)
	clear_button.pressed.connect(func(): phone_number_input.clear())
	call_button.pressed.connect(_dial_phone_cheat)
	close_button.pressed.connect(_toggle_phone_menu)


func _toggle_phone_menu() -> void:
	if not is_instance_valid(phone_menu_panel):
		return
	phone_menu_panel.visible = not phone_menu_panel.visible
	if phone_menu_panel.visible:
		phone_number_input.grab_focus()


func _phone_add_digit(digit: String) -> void:
	if is_instance_valid(phone_number_input):
		phone_number_input.text += digit

func _select_phone_contact(number: String) -> void:
	if is_instance_valid(phone_number_input):
		phone_number_input.text = number
		phone_number_input.caret_column = phone_number_input.text.length()


func _dial_phone_cheat() -> void:
	if not is_instance_valid(phone_number_input):
		return
	var number := phone_number_input.text.replace("-", "").replace(" ", "")
	var phone_cheats := {
		"19996663969": "MONEY",
		"19997334555": "REFILL",
		"19996487669": "NITRO",
		"19993290001": "DAY",
		"19994668444": "NIGHT",
		"19993492277": "FIXCAR",
		"19993547227": "FLIPCAR"
	}
	if not phone_cheats.has(number):
		status_label.text = "PHONE  •  Number not recognised"
		return
	cheat_code_input.text = String(phone_cheats[number])
	_apply_cheat_code()
	phone_number_input.clear()


func _build_life_menu(layer: CanvasLayer) -> void:
	var life_button := _make_button("LIFE / MISSIONS", 148)
	life_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	life_button.position = Vector2(12, 112)
	life_button.size = Vector2(148, 42)
	life_button.custom_minimum_size = Vector2(148, 42)
	layer.add_child(life_button)
	life_button.pressed.connect(_toggle_life_menu)
	weather_button = _make_button("WEATHER: CLEAR", 132)
	weather_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	weather_button.position = Vector2(12, 158)
	weather_button.size = Vector2(132, 40)
	weather_button.custom_minimum_size = Vector2(132, 40)
	layer.add_child(weather_button)
	weather_button.pressed.connect(_toggle_weather)
	life_menu_panel = PanelContainer.new()
	life_menu_panel.set_anchors_preset(Control.PRESET_CENTER)
	life_menu_panel.position = Vector2(-180, -210)
	life_menu_panel.size = Vector2(360, 420)
	life_menu_panel.custom_minimum_size = Vector2(360, 420)
	life_menu_panel.z_index = 60
	life_menu_panel.visible = false
	life_menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(life_menu_panel)
	var life_scroll := ScrollContainer.new()
	life_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	life_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	life_menu_panel.add_child(life_scroll)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	life_scroll.add_child(content)
	var heading := Label.new()
	heading.text = "PERSONAL LIFE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 22)
	content.add_child(heading)
	life_character_label = Label.new()
	life_character_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	life_character_label.add_theme_font_size_override("font_size", 18)
	content.add_child(life_character_label)
	life_profile_label = Label.new()
	life_profile_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	life_profile_label.custom_minimum_size.y = 48
	content.add_child(life_profile_label)
	world_stats_label = Label.new()
	world_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	world_stats_label.custom_minimum_size.y = 74
	world_stats_label.add_theme_font_size_override("font_size", 12)
	content.add_child(world_stats_label)
	mission_catalog_label = Label.new()
	mission_catalog_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_catalog_label.custom_minimum_size.y = 84
	mission_catalog_label.add_theme_font_size_override("font_size", 13)
	content.add_child(mission_catalog_label)
	side_job_label = Label.new()
	side_job_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side_job_label.custom_minimum_size.y = 54
	side_job_label.add_theme_font_size_override("font_size", 13)
	content.add_child(side_job_label)
	life_mission_label = Label.new()
	life_mission_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	life_mission_label.custom_minimum_size.y = 78
	content.add_child(life_mission_label)
	var home_button := _make_button("GO TO MY HOME", 300)
	content.add_child(home_button)
	home_button.pressed.connect(_go_to_character_home)
	life_track_button = _make_button("START PERSONAL MISSION", 300)
	content.add_child(life_track_button)
	life_track_button.pressed.connect(_toggle_personal_mission)
	side_job_button = _make_button("START SIDE JOB", 300)
	content.add_child(side_job_button)
	side_job_button.pressed.connect(_toggle_side_job)
	var save_button := _make_button("SAVE GAME NOW", 300)
	content.add_child(save_button)
	save_button.pressed.connect(_manual_save_game)
	var close_button := _make_button("CLOSE", 300)
	content.add_child(close_button)
	close_button.pressed.connect(_toggle_life_menu)
	_update_life_menu()
	_build_story_dialogue_panel(layer)
	personal_mission_marker = MeshInstance3D.new()
	personal_mission_marker.name = "PersonalMissionBeacon"
	var beacon_mesh := CylinderMesh.new()
	beacon_mesh.top_radius = 1.45
	beacon_mesh.bottom_radius = 1.45
	beacon_mesh.height = 0.12
	personal_mission_marker.mesh = beacon_mesh
	personal_mission_marker.material_override = _mat(Color(1.0, 0.72, 0.12))
	_instantiate_world_asset("Dhaka_Story_Evidence_Case", personal_mission_marker, Vector3(0.0, 0.0, 0.0), Vector3(0.82, 0.82, 0.82))
	personal_mission_marker.visible = false
	add_child(personal_mission_marker)
	side_job_marker = MeshInstance3D.new()
	side_job_marker.name = "SideJobBeacon"
	var side_beacon_mesh := CylinderMesh.new()
	side_beacon_mesh.top_radius = 1.15
	side_beacon_mesh.bottom_radius = 1.15
	side_beacon_mesh.height = 0.16
	side_job_marker.mesh = side_beacon_mesh
	side_job_marker.material_override = _mat(Color(0.15, 0.78, 1.0))
	side_job_marker.visible = false
	add_child(side_job_marker)
	if side_job_active:
		if side_job_index == 2:
			passenger_trip.start()
			_spawn_side_job_passenger()
			if side_job_stage == 1:
				passenger_trip.pickup(true)
				_attach_side_job_passenger_to_car()
		_update_side_job(0.0)


func _build_story_dialogue_panel(layer: CanvasLayer) -> void:
	story_letterbox_top = ColorRect.new()
	story_letterbox_top.name = "StoryLetterboxTop"
	story_letterbox_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	story_letterbox_top.offset_bottom = 26.0
	story_letterbox_top.color = Color(0.0, 0.0, 0.0, 0.88)
	story_letterbox_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_letterbox_top.visible = false
	story_letterbox_top.z_index = 29
	layer.add_child(story_letterbox_top)
	story_letterbox_bottom = ColorRect.new()
	story_letterbox_bottom.name = "StoryLetterboxBottom"
	story_letterbox_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	story_letterbox_bottom.offset_top = -26.0
	story_letterbox_bottom.color = Color(0.0, 0.0, 0.0, 0.88)
	story_letterbox_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_letterbox_bottom.visible = false
	story_letterbox_bottom.z_index = 29
	layer.add_child(story_letterbox_bottom)
	story_dialogue_panel = PanelContainer.new()
	story_dialogue_panel.name = "StoryCinematicDialogue"
	story_dialogue_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	story_dialogue_panel.offset_left = 16.0
	story_dialogue_panel.offset_top = -188.0
	story_dialogue_panel.offset_right = -16.0
	story_dialogue_panel.offset_bottom = -14.0
	story_dialogue_panel.custom_minimum_size = Vector2(0.0, 174.0)
	story_dialogue_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_dialogue_panel.visible = false
	story_dialogue_panel.z_index = 30
	layer.add_child(story_dialogue_panel)
	var dialogue_layout := VBoxContainer.new()
	dialogue_layout.add_theme_constant_override("separation", 8)
	story_dialogue_panel.add_child(dialogue_layout)
	story_dialogue_title = Label.new()
	story_dialogue_title.add_theme_font_size_override("font_size", 18)
	story_dialogue_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_layout.add_child(story_dialogue_title)
	story_dialogue_text = Label.new()
	story_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	story_dialogue_text.add_theme_font_size_override("font_size", 15)
	dialogue_layout.add_child(story_dialogue_text)
	story_dialogue_continue = _make_button("CONTINUE", 180)
	story_dialogue_continue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dialogue_layout.add_child(story_dialogue_continue)
	story_dialogue_continue.pressed.connect(_on_story_dialogue_continue)


func _start_cinematic_story_sequence(mission: Dictionary) -> void:
	var director := get_node_or_null("Cinematic_Mission_Director")
	if director == null:
		_show_story_dialogue("CHAPTER %d  •  %s" % [int(mission.get("chapter", 1)), String(mission.get("title", "STORY"))], String(mission.get("briefing", "")))
		return
	var beats: Array[Dictionary] = [
		{"kind": "camera", "intent": "establishing", "duration": 0.75},
		{"kind": "dialogue", "speaker": character_names[character_index].to_upper(), "line": String(mission.get("briefing", "")), "duration": 4.2},
		{"kind": "objective", "title": String(mission.get("title", "Story objective")), "duration": 0.0}
	]
	director.call("begin", "story_%d_%d" % [character_index, int(mission.get("chapter", 1))], beats, player)


func _on_cinematic_dialogue_requested(speaker: String, line: String, duration: float) -> void:
	var performance := get_node_or_null("Character_Performance_Director")
	if performance != null and is_instance_valid(player):
		performance.call("set_speaking", player, true)
	_show_story_dialogue(speaker, line)
	if performance != null:
		await get_tree().create_timer(maxf(duration, 0.5)).timeout
		if is_instance_valid(performance) and is_instance_valid(player):
			performance.call("set_speaking", player, false)


func _on_cinematic_camera_intent(_intent: String, _duration: float, _focus: Node3D) -> void:
	_play_story_camera_beat()


func _show_story_dialogue(title_text: String, dialogue_text: String) -> void:
	if not is_instance_valid(story_dialogue_panel):
		return
	story_interaction_pending = false
	story_dialogue_title.text = title_text
	story_dialogue_text.text = dialogue_text
	story_dialogue_continue.text = "CONTINUE"
	story_dialogue_panel.visible = true
	story_letterbox_top.visible = true
	story_letterbox_bottom.visible = true
	_play_story_camera_beat()


func _show_story_objective_prompt(mission: Dictionary) -> void:
	if story_interaction_pending or not is_instance_valid(story_dialogue_panel):
		return
	story_interaction_pending = true
	story_dialogue_title.text = "OBJECTIVE REACHED  •  INTERACT"
	story_dialogue_text.text = String(mission.get("interaction", "You reached the objective. Tap INTERACT to continue the story."))
	story_dialogue_continue.text = "INTERACT"
	story_dialogue_panel.visible = true
	story_letterbox_top.visible = true
	story_letterbox_bottom.visible = true
	_play_story_camera_beat()


func _play_story_camera_beat() -> void:
	if is_instance_valid(story_camera_tween):
		story_camera_tween.kill()
	story_camera_tween = create_tween()
	story_camera_tween.tween_property(self, "story_camera_fov_offset", -3.5, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	story_camera_tween.tween_interval(1.0)
	story_camera_tween.tween_property(self, "story_camera_fov_offset", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_story_dialogue_continue() -> void:
	if story_interaction_pending:
		_complete_current_personal_mission()
	else:
		_close_story_dialogue()


func _close_story_dialogue() -> void:
	story_interaction_pending = false
	if is_instance_valid(story_dialogue_panel):
		story_dialogue_panel.visible = false
	if is_instance_valid(story_letterbox_top):
		story_letterbox_top.visible = false
	if is_instance_valid(story_letterbox_bottom):
		story_letterbox_bottom.visible = false
	if is_instance_valid(story_camera_tween):
		story_camera_tween.kill()
	story_camera_fov_offset = 0.0


func _toggle_life_menu() -> void:
	if driving:
		status_label.text = "Exit the vehicle before opening Personal Life"
		return
	life_menu_panel.visible = not life_menu_panel.visible
	_update_life_menu()


func _get_character_profile(index: int) -> String:
	match index:
		0:
			return "Family man • protects his neighbourhood • steady driver"
		1:
			return "Ambitious street racer • quick on foot • chasing a new start"
		_:
			return "Independent fixer • lives by his own rules • tough and patient"


func _get_personal_missions(index: int) -> Array[Dictionary]:
	var missions := StoryDirector.get_missions(index, character_home_positions[index])
	missions.append_array(StoryDirector.get_bonus_missions(index, character_home_positions[index]))
	missions.append_array(StoryDirector.get_major_operation_missions(index))
	# The shared finale unlocks only after all three personal arcs are complete.
	if index == 0 and StoryDirector.can_unlock_shared_finale(character_mission_completed):
		missions.append_array(StoryDirector.get_shared_finale(character_home_positions[index]))
	return missions


func _get_personal_mission_catalog_text(index: int) -> String:
	var missions := _get_personal_missions(index)
	var completed := character_mission_completed[index]
	var current_step := character_mission_steps[index]
	var lines: Array[String] = [StoryDirector.get_arc_name(index) + "  •  PERSONAL STORY ARC"]
	for mission_index in range(missions.size()):
		var mission: Dictionary = missions[mission_index]
		var state := "LOCKED"
		if mission_index < completed:
			state = "COMPLETED"
		elif mission_index == current_step:
			state = "TRACKING" if character_mission_active[index] else "AVAILABLE"
		lines.append("%d. %s  •  %s  •  $%d" % [mission_index + 1, mission["title"], state, int(mission["reward"])])
	return "\n".join(lines)


func _get_world_statistics_text() -> String:
	var total_completed := 0
	for completed_count in character_mission_completed:
		total_completed += int(completed_count)
	var vehicle_name := "SUV" if selected_suv else "SPORT SEDAN"
	return "CITY PROFILE  •  Reputation %d\nSTORY  •  %d/37 chapters completed  |  SIDE JOBS %d\nWALLET  •  $%d  |  WATER %d  |  SNACK %d\nTRAFFIC  •  %d speed-camera fines\nVEHICLE  •  %s  |  Fuel %.0f%%  |  Condition %.0f%%" % [city_reputation, total_completed, side_job_completed, cash_balance, water_bottles, snack_bars, traffic_law_system.total_fines, vehicle_name, fuel_level, vehicle_condition]


func _manual_save_game() -> void:
	_save_game_settings()
	if is_instance_valid(status_label):
		status_label.text = "GAME SAVED  •  Progress, vehicle and settings stored"


func _update_life_menu() -> void:
	if not is_instance_valid(life_character_label):
		return
	var index := character_index
	var missions := _get_personal_missions(index)
	var step := character_mission_steps[index]
	if is_instance_valid(side_job_label):
		if side_job_active:
			var stage_text := "PICKUP" if side_job_stage == 0 else "DELIVERY"
			side_job_label.text = "SIDE JOB ACTIVE  •  %s\n%s  •  %ds remaining" % [side_job_names[side_job_index], stage_text, int(ceil(side_job_time_remaining))]
			side_job_button.text = "CANCEL SIDE JOB"
		else:
			side_job_label.text = "REPEATABLE SIDE JOBS  •  %d completed\nPick up a parcel and deliver it before the 180-second timer ends." % side_job_completed
			side_job_button.text = "START SIDE JOB  •  $%d+" % side_job_rewards[side_job_index]
	life_character_label.text = character_names[index] + "  •  " + character_home_names[index]
	life_profile_label.text = _get_character_profile(index) + "\nPersonal funds: $%d" % cash_balance
	mission_catalog_label.text = _get_personal_mission_catalog_text(index)
	world_stats_label.text = _get_world_statistics_text()
	if step >= missions.size():
		life_mission_label.text = "STORY MODE COMPLETE  •  %d/%d chapters finished" % [character_mission_completed[index], missions.size()]
		life_track_button.text = "STORY MODE COMPLETE"
		life_track_button.disabled = true
	else:
		var mission: Dictionary = missions[step]
		life_mission_label.text = "CHAPTER %d/%d  •  %s\n%s\nProgress: %d/%d" % [int(mission["chapter"]), missions.size(), StoryDirector.get_arc_name(index), mission["detail"], character_mission_completed[index], missions.size()]
		life_track_button.disabled = false
		life_track_button.text = "STOP TRACKING" if character_mission_active[index] else "START STORY CHAPTER"


func _rest_at_home() -> void:
	if driving:
		return
	if player.global_position.distance_to(character_home_positions[character_index]) >= 9.0:
		status_label.text = "Move inside your own home to rest"
		return
	stamina = 100.0
	if is_instance_valid(stamina_label):
		stamina_label.text = "STAMINA  100%"
	status_label.text = "HOME  •  Rested and progress saved"
	_save_game_settings()


func _go_to_character_home() -> void:
	if driving:
		status_label.text = "Exit the car before travelling home"
		return
	player.global_position = character_home_positions[character_index] + Vector3(0, 1.2, -7.5)
	player.velocity = Vector3.ZERO
	camera_yaw = 0.0
	status_label.text = "HOME  •  Arrived at %s" % character_home_names[character_index]
	life_menu_panel.visible = false
	_save_game_settings()


func _toggle_personal_mission() -> void:
	if side_job_active:
		status_label.text = "Finish or cancel the active side job first"
		return
	var index := character_index
	var available_missions := _get_personal_missions(index)
	if character_mission_steps[index] >= available_missions.size():
		return
	character_mission_active[index] = not character_mission_active[index]
	if character_mission_active[index]:
		var mission: Dictionary = available_missions[character_mission_steps[index]]
		character_mission_route_stage[index] = 0
		character_mission_time_remaining[index] = float(mission.get("time_limit", 0.0))
		var mission_route: Array = mission.get("route_points", [])
		var beacon_target: Vector3 = mission_route[0] if not mission_route.is_empty() else mission["target"]
		status_label.text = "CHAPTER %d  •  %s" % [int(mission["chapter"]), mission["title"]]
		mission_label.text = "%s  •  %s" % [character_names[index], mission["briefing"]]
		_start_cinematic_story_sequence(mission)
		personal_mission_marker.global_position = Vector3(beacon_target.x, 0.18, beacon_target.z)
		personal_mission_marker.visible = true
	else:
		var cinematic_director := get_node_or_null("Cinematic_Mission_Director")
		if cinematic_director != null:
			cinematic_director.call("force_finish", false)
		personal_mission_marker.visible = false
		status_label.text = "Personal mission tracking paused"
		mission_label.text = "FREE ROAM  •  %s's Dhaka" % character_names[index]
	_update_life_menu()
	_refresh_mission_select_panel()
	_save_game_settings()


func _toggle_side_job() -> void:
	if side_job_active:
		side_job_active = false
		side_job_time_remaining = 0.0
		side_job_stage = 0
		if is_instance_valid(side_job_marker):
			side_job_marker.visible = false
		passenger_trip.cancel()
		_clear_side_job_passenger()
		status_label.text = "SIDE JOB CANCELLED"
		mission_label.text = "FREE ROAM  •  %s's Dhaka" % character_names[character_index]
		_update_life_menu()
		_save_game_settings()
		return
	if character_mission_active[character_index]:
		status_label.text = "Finish your personal mission before starting a side job"
		return
	side_job_active = true
	side_job_stage = 0
	side_job_time_remaining = side_job_time_limit
	if side_job_index == 2:
		passenger_trip.start()
		_spawn_side_job_passenger()
	var pickup: Vector3 = side_job_pickups[side_job_index]
	if is_instance_valid(side_job_marker):
		side_job_marker.global_position = Vector3(pickup.x, 0.18, pickup.z)
		side_job_marker.visible = true
	status_label.text = "SIDE JOB ACCEPTED  •  Collect the package"
	mission_label.text = "%s  •  PICKUP  •  180s" % side_job_names[side_job_index]
	_update_life_menu()
	_save_game_settings()


func _spawn_side_job_passenger() -> void:
	_clear_side_job_passenger()
	side_job_passenger = Node3D.new()
	side_job_passenger.name = "TaxiPassenger"
	side_job_passenger.position = side_job_pickups[2] + Vector3(0.0, 1.0, 0.0)
	# Reuse the same authored, rigged Felix character model used by the player cast.
	var passenger_visual := _load_protagonist_model(1)
	if passenger_visual == null:
		passenger_visual = _build_original_hero_visual(1)
	passenger_visual.name = "TaxiPassenger_Felix"
	side_job_passenger.add_child(passenger_visual)
	var fare_tag := Label3D.new()
	fare_tag.text = "TAXI PASSENGER"
	fare_tag.position = Vector3(0.0, 2.35, 0.0)
	fare_tag.font_size = 24
	fare_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fare_tag.modulate = Color(0.35, 0.92, 1.0)
	side_job_passenger.add_child(fare_tag)
	add_child(side_job_passenger)


func _attach_side_job_passenger_to_car() -> void:
	if not is_instance_valid(side_job_passenger) or not is_instance_valid(car):
		return
	side_job_passenger.reparent(car, false)
	side_job_passenger.position = Vector3(0.72, 1.78, 0.08)
	side_job_passenger.rotation = Vector3.ZERO


func _clear_side_job_passenger() -> void:
	if is_instance_valid(side_job_passenger):
		side_job_passenger.queue_free()
	side_job_passenger = null


func _update_side_job(delta: float) -> void:
	if not side_job_active:
		return
	side_job_time_remaining = maxf(0.0, side_job_time_remaining - maxf(delta, 0.0))
	if side_job_time_remaining <= 0.0:
		side_job_active = false
		side_job_stage = 0
		passenger_trip.cancel()
		_clear_side_job_passenger()
		if is_instance_valid(side_job_marker):
			side_job_marker.visible = false
		status_label.text = "SIDE JOB FAILED  •  Time expired"
		mission_label.text = "FREE ROAM  •  %s's Dhaka" % character_names[character_index]
		_update_life_menu()
		_save_game_settings()
		return
	var target: Vector3 = side_job_pickups[side_job_index] if side_job_stage == 0 else side_job_dropoffs[side_job_index]
	if is_instance_valid(side_job_marker):
		side_job_marker.global_position = Vector3(target.x, 0.18, target.z)
		side_job_marker.visible = true
	var actor_position: Vector3 = car.global_position if driving and is_instance_valid(car) else player.global_position
	var distance := actor_position.distance_to(target)
	var stage_name := "PICKUP" if side_job_stage == 0 else "DELIVERY"
	mission_label.text = "%s  •  %s  •  %dm  •  %ds" % [side_job_names[side_job_index], stage_name, int(distance), int(ceil(side_job_time_remaining))]
	if distance > 6.0:
		return
	if side_job_index == 2 and side_job_stage == 1 and not driving:
		mission_label.text = "TAXI FARE  •  PASSENGER ON BOARD  •  ENTER VEHICLE"
		return
	if side_job_stage == 0:
		if side_job_index == 2:
			if not passenger_trip.pickup(driving):
				status_label.text = "TAXI PICKUP  •  Enter your vehicle to collect the passenger"
				return
			_attach_side_job_passenger_to_car()
		side_job_stage = 1
		var dropoff: Vector3 = side_job_dropoffs[side_job_index]
		if is_instance_valid(side_job_marker):
			side_job_marker.global_position = Vector3(dropoff.x, 0.18, dropoff.z)
		status_label.text = "PASSENGER ON BOARD  •  Drive safely to the destination" if side_job_index == 2 else "PACKAGE COLLECTED  •  Deliver it before time runs out"
		_save_game_settings()
		return
	if side_job_index == 2 and not passenger_trip.deliver(driving):
		status_label.text = "TAXI FARE  •  Keep the passenger in your vehicle"
		return
	var reward := side_job_rewards[side_job_index] + int(floor(side_job_time_remaining / 30.0)) * 10
	side_job_completed += 1
	side_job_index = (side_job_index + 1) % side_job_names.size()
	side_job_active = false
	side_job_stage = 0
	side_job_time_remaining = 0.0
	passenger_trip.reset()
	_clear_side_job_passenger()
	if is_instance_valid(side_job_marker):
		side_job_marker.visible = false
	cash_balance += reward
	_refresh_wallet()
	status_label.text = "SIDE JOB COMPLETE  •  +$%d  •  %d completed" % [reward, side_job_completed]
	mission_label.text = "%s  •  FREE ROAM" % character_names[character_index]
	_update_life_menu()
	_save_game_settings()


func _update_personal_life() -> void:
	var index := character_index
	var available_missions := _get_personal_missions(index)
	if not character_mission_active[index] or character_mission_steps[index] >= available_missions.size():
		return
	var mission: Dictionary = available_missions[character_mission_steps[index]]
	var route: Array = mission.get("route_points", [])
	var route_stage := character_mission_route_stage[index]
	var target: Vector3 = route[route_stage] if not route.is_empty() and route_stage < route.size() else mission["target"]
	if is_instance_valid(personal_mission_marker):
		personal_mission_marker.global_position = Vector3(target.x, 0.18, target.z)
		personal_mission_marker.visible = true
	# Short challenge missions have multiple gates and a forgiving retry timer.
	if not route.is_empty():
		character_mission_time_remaining[index] = maxf(0.0, character_mission_time_remaining[index] - get_process_delta_time())
		if character_mission_time_remaining[index] <= 0.0:
			character_mission_route_stage[index] = 0
			character_mission_time_remaining[index] = float(mission.get("time_limit", 110.0))
			status_label.text = "TIME UP  •  ROUTE RESET  •  TRY AGAIN"
	var mission_actor_position: Vector3 = car.global_position if driving and is_instance_valid(car) else player.global_position
	var mission_distance := mission_actor_position.distance_to(target)
	var travel_mode := "DRIVING" if driving else "ON FOOT"
	var requires_vehicle := bool(mission.get("requires_vehicle", false))
	var requires_on_foot := bool(mission.get("requires_on_foot", false))
	if requires_vehicle and not driving:
		mission_label.text = "%s  •  %s  •  GET IN YOUR VEHICLE  •  %dm" % [character_names[index], String(mission["title"]), int(mission_distance)]
		return
	if requires_on_foot and driving:
		mission_label.text = "%s  •  %s  •  PARK AND EXIT VEHICLE  •  %dm" % [character_names[index], String(mission["title"]), int(mission_distance)]
		return
	mission_label.text = "%s  •  %s  •  %dm %s" % [character_names[index], String(mission["title"]), int(mission_distance), travel_mode]
	if not route.is_empty():
		mission_label.text += "  •  GATE %d/%d  •  %ds" % [route_stage + 1, route.size(), int(ceil(character_mission_time_remaining[index]))]
		mission_label.text += "\nNEXT STEP: Reach the highlighted checkpoint. Follow the GPS route; do not skip gates."
	else:
		mission_label.text += "\nOBJECTIVE: " + String(mission.get("interaction", "Reach the marked location and interact."))
	if requires_vehicle:
		mission_label.text += "\nMISSION RULE: Stay in your vehicle."
	elif requires_on_foot:
		mission_label.text += "\nMISSION RULE: Exit your vehicle before approaching the objective."
	if mission_distance <= 5.5:
		if not route.is_empty() and route_stage < route.size() - 1:
			character_mission_route_stage[index] += 1
			var next_point: Vector3 = route[character_mission_route_stage[index]]
			personal_mission_marker.global_position = Vector3(next_point.x, 0.18, next_point.z)
			status_label.text = "CHECKPOINT %d/%d  •  KEEP MOVING" % [character_mission_route_stage[index], route.size()]
		else:
			_show_story_objective_prompt(mission)


func _complete_current_personal_mission() -> void:
	var index := character_index
	var available_missions := _get_personal_missions(index)
	if not character_mission_active[index] or character_mission_steps[index] >= available_missions.size():
		_close_story_dialogue()
		return
	var mission: Dictionary = available_missions[character_mission_steps[index]]
	var route: Array = mission.get("route_points", [])
	var target: Vector3 = mission["target"]
	if not route.is_empty() and character_mission_route_stage[index] < route.size() - 1:
		status_label.text = "MISSION  •  Clear every route gate first"
		_close_story_dialogue()
		return
	var actor_position: Vector3 = car.global_position if driving and is_instance_valid(car) else player.global_position
	if actor_position.distance_to(target) > 5.5:
		status_label.text = "OBJECTIVE  •  Move closer before interacting"
		_close_story_dialogue()
		return
	if bool(mission.get("requires_vehicle", false)) and not driving:
		status_label.text = "OBJECTIVE  •  Enter your vehicle first"
		_close_story_dialogue()
		return
	if bool(mission.get("requires_on_foot", false)) and driving:
		status_label.text = "OBJECTIVE  •  Park and exit your vehicle first"
		_close_story_dialogue()
		return
	var cinematic_director := get_node_or_null("Cinematic_Mission_Director")
	if cinematic_director != null:
		cinematic_director.call("force_finish", true)
	var reward := int(mission["reward"])
	character_mission_route_stage[index] = 0
	character_mission_time_remaining[index] = 0.0
	character_mission_steps[index] += 1
	character_mission_completed[index] += 1
	character_mission_active[index] = false
	story_interaction_pending = false
	if is_instance_valid(personal_mission_marker):
		personal_mission_marker.visible = false
	cash_balance += reward
	_refresh_wallet()
	status_label.text = "CHAPTER %d COMPLETE  •  +$%d" % [int(mission["chapter"]), reward]
	mission_label.text = "%s  •  %s" % [character_names[index], mission["completion"]]
	_show_story_dialogue("CHAPTER %d COMPLETE" % int(mission["chapter"]), String(mission["completion"]))
	_update_life_menu()
	_refresh_mission_select_panel()
	_save_game_settings()


func _toggle_pause_menu() -> void:
	var opening := not pause_menu_panel.visible
	pause_menu_panel.visible = opening
	if is_instance_valid(pause_menu_backdrop):
		pause_menu_backdrop.visible = opening
	get_tree().paused = opening
	if opening:
		steer_input = 0.0
		left_steer_held = false
		right_steer_held = false
		throttle_input = 0.0
		move_dir = Vector2.ZERO
		brake_pressed = false
		nitro_pressed = false
		drift_pressed = false
		if engine_audio and engine_audio.playing:
			engine_audio.stop()



func _toggle_day_night() -> void:
	time_of_day = 0.78 if time_of_day < 0.5 else 0.32
	_update_day_night_visuals()
	_update_day_night_button()
	_update_world_clock()
	_save_game_settings()
	if is_instance_valid(status_label):
		status_label.text = "WORLD TIME  •  %s" % _get_time_of_day_name()

func _get_time_of_day_name() -> String:
	if time_of_day < 0.22 or time_of_day >= 0.78:
		return "NIGHT"
	if time_of_day < 0.32 or time_of_day >= 0.68:
		return "SUNRISE / SUNSET"
	return "DAY"


func _update_world_clock() -> void:
	if not is_instance_valid(world_clock_label):
		return
	var total_minutes := int(floor(time_of_day * 1440.0)) % 1440
	var hour := int(total_minutes / 60)
	var minute := total_minutes % 60
	world_clock_label.text = "DHAKA TIME  %02d:%02d  •  %s" % [hour, minute, _get_time_of_day_name()]

func _update_day_night_button() -> void:
	if is_instance_valid(day_night_button):
		day_night_button.text = "SKIP TO NIGHT" if time_of_day < 0.5 else "SKIP TO DAY"

func _update_day_night_visuals() -> void:
	if not is_instance_valid(city_sun) or city_environment == null:
		return
	var angle := time_of_day * TAU - PI * 0.5
	var daylight := clampf(sin(angle) * 1.8 + 0.15, 0.06, 1.0)
	var night_factor := 1.0 - daylight
	city_sun.rotation_degrees = Vector3(-180.0 + time_of_day * 360.0, -30.0, 0.0)
	var rain_light_factor := 0.74 if rain_enabled else 1.0
	city_sun.light_energy = lerpf(0.12, 1.25, daylight) * rain_light_factor
	city_sun.light_color = Color(1.0, 0.72, 0.48).lerp(Color(1.0, 0.96, 0.86), daylight)
	city_environment.ambient_light_color = Color(0.12, 0.17, 0.30).lerp(Color(0.62, 0.68, 0.76), daylight)
	city_environment.ambient_light_energy = lerpf(0.28, 0.88, daylight) * (0.84 if rain_enabled else 1.0)
	city_sun.light_indirect_energy = 0.72 if rain_enabled else 1.0
	city_environment.ambient_light_sky_contribution = lerpf(0.12, 0.38, daylight)
	# Blend the procedural sky and distance haze through dawn, daylight and night.
	if city_sky_material != null:
		city_sky_material.sky_top_color = Color(0.018, 0.035, 0.095).lerp(Color(0.12, 0.29, 0.48), daylight)
		city_sky_material.sky_horizon_color = Color(0.12, 0.16, 0.27).lerp(Color(0.68, 0.76, 0.82), daylight)
		city_sky_material.ground_bottom_color = Color(0.018, 0.022, 0.035).lerp(Color(0.10, 0.12, 0.13), daylight)
		city_sky_material.ground_horizon_color = Color(0.09, 0.12, 0.19).lerp(Color(0.48, 0.50, 0.48), daylight)
		var daylight_fog := Color(0.12, 0.16, 0.25).lerp(Color(0.62, 0.69, 0.74), daylight)
		city_environment.fog_light_color = daylight_fog.lerp(Color(0.43, 0.51, 0.59), 0.42) if rain_enabled else daylight_fog
		# Weather-aware atmospheric depth: rain lowers distant contrast while keeping
		# the density bounded for the Android GL Compatibility renderer.
		var preset_fog_density: float = [0.0008, 0.0011, 0.00135][graphics_quality]
		var rain_haze := 1.0 + (0.65 if rain_enabled else 0.0) + night_factor * 0.08
		city_environment.fog_density = preset_fog_density * rain_haze
		city_environment.fog_sky_affect = 0.22 + (0.08 if rain_enabled else 0.0)
	# Time-aware filmic grading: warm dawn/dusk, neutral daylight and restrained cool nights.
	if city_environment.adjustment_enabled:
		var twilight := clampf(1.0 - absf(daylight - 0.42) / 0.42, 0.0, 1.0)
		var night_grade := night_factor * 0.72
		city_environment.adjustment_contrast = [1.025, 1.045, 1.075][graphics_quality] + twilight * 0.018 + night_grade * 0.012
		city_environment.adjustment_saturation = [1.035, 1.07, 1.12][graphics_quality] - night_grade * 0.13 - (0.08 if rain_enabled else 0.0)
		city_environment.adjustment_brightness = 1.0 - night_grade * 0.035 - (0.025 if rain_enabled else 0.0)
	# Keep glow subtle by day and let emissive signs/lights read at night.
	if graphics_quality >= 1:
		city_environment.glow_intensity = lerpf([0.0, 0.24, 0.34][graphics_quality], 0.42, night_factor)
		city_environment.glow_bloom = 0.018 + night_factor * 0.025
	else:
		city_environment.glow_intensity = 0.0
		city_environment.glow_bloom = 0.0
	var desired_night_lighting := 1 if night_factor > 0.62 else 0
	if desired_night_lighting != night_lighting_state:
		night_lighting_state = desired_night_lighting
		_refresh_nearby_city_lights()
	# Airport edge markers switch on at night without adding dozens of dynamic lights.
	var airport_runway_lights := get_node_or_null("East_Dhaka_International_Airport/Airport_Runway_Edge_Lights")
	if airport_runway_lights is Node3D:
		airport_runway_lights.visible = night_factor > 0.45
	if is_instance_valid(day_night_button):
		_update_day_night_button()


func _refresh_nearby_city_lights() -> void:
	# Keep only local point lights active; distant lamps add cost without helping the current view.
	var actor_position := Vector3.ZERO
	if driving and is_instance_valid(car):
		actor_position = car.global_position
	elif is_instance_valid(player):
		actor_position = player.global_position
	var enable_night_lights := night_lighting_state == 1
	var street_radius: float = [55.0, 90.0, 120.0][graphics_quality]
	var home_radius: float = [40.0, 65.0, 85.0][graphics_quality]
	for street_light in city_street_lights:
		street_light.visible = enable_night_lights and street_light.global_position.distance_squared_to(actor_position) <= street_radius * street_radius
	for home_light in home_interior_lights:
		home_light.visible = enable_night_lights and home_light.global_position.distance_squared_to(actor_position) <= home_radius * home_radius
	# Emissive window glass suggests occupied buildings without adding costly point lights.
	for window_material in city_window_materials:
		window_material.emission_energy_multiplier = 0.62 if enable_night_lights else 0.0


func _update_graphics_quality_button() -> void:
	if is_instance_valid(graphics_quality_button):
		var names: Array[String] = ["STANDARD", "HIGH", "ULTRA"]
		graphics_quality_button.text = "GRAPHICS: " + names[graphics_quality]


func _cycle_graphics_quality() -> void:
	graphics_quality = (graphics_quality + 1) % 3
	if is_instance_valid(wildlife_director):
		wildlife_director.call("set_quality", graphics_quality)
	if is_instance_valid(world_population_director):
		world_population_director.call("set_quality", graphics_quality)
	_apply_graphics_upgrade()
	_update_graphics_quality_button()
	_update_settings_panel_labels()
	_save_game_settings()
	if is_instance_valid(status_label):
		status_label.text = "GRAPHICS PRESET  •  " + ["STANDARD", "HIGH", "ULTRA"][graphics_quality]

func _toggle_cheat_codes() -> void:
	cheat_codes_enabled = not cheat_codes_enabled
	_update_cheat_codes_button()
	_save_game_settings()
	if is_instance_valid(status_label):
		status_label.text = "CHEAT CODES  •  %s" % ("ENABLED" if cheat_codes_enabled else "DISABLED")


func _apply_cheat_code() -> void:
	if not cheat_codes_enabled:
		status_label.text = "CHEATS DISABLED  •  Turn CHEAT CODES ON first"
		return
	var code := cheat_code_input.text.strip_edges().to_upper()
	match code:
		"MONEY":
			cash_balance += 1000
			character_cash[character_index] = cash_balance
			_refresh_wallet()
			_save_game_settings()
			status_label.text = "CHEAT ACTIVATED  •  $1,000 added to this character"
		"REFILL":
			stamina = 100.0
			water_bottles += 3
			nitro_energy = 3.0
			_refresh_wallet()
			_save_game_settings()
			status_label.text = "CHEAT ACTIVATED  •  Stamina, water and nitro refilled"
		"NITRO":
			nitro_energy = 3.0
			status_label.text = "CHEAT ACTIVATED  •  Nitro refilled"
		"DAY":
			time_of_day = 0.32
			_update_day_night_visuals()
			_update_world_clock()
			_update_day_night_button()
			_save_game_settings()
			status_label.text = "CHEAT ACTIVATED  •  Dhaka daytime"
		"NIGHT":
			time_of_day = 0.82
			_update_day_night_visuals()
			_update_world_clock()
			_update_day_night_button()
			_save_game_settings()
			status_label.text = "CHEAT ACTIVATED  •  Dhaka nighttime"
		"FIXCAR":
			if not is_instance_valid(car):
				status_label.text = "VEHICLE RESET  •  No vehicle available"
			else:
				speed = 0.0
				car.velocity = Vector3.ZERO
				car.rotation.x = 0.0
				car.rotation.z = 0.0
				car.global_position.y = maxf(car.global_position.y, 0.8)
				status_label.text = "CHEAT ACTIVATED  •  Vehicle reset"
		"FLIPCAR":
			if not is_instance_valid(car):
				status_label.text = "VEHICLE FLIP  •  No vehicle available"
			else:
				car.velocity = Vector3.ZERO
				car.rotation = Vector3(0.0, car.rotation.y, 0.0)
				car.global_position.y = maxf(car.global_position.y, 0.8)
				speed = 0.0
				status_label.text = "CHEAT ACTIVATED  •  Vehicle flipped upright"
		_:
			status_label.text = "UNKNOWN CODE  •  Check the phone contacts for available cheats"
	if is_instance_valid(cheat_code_input):
		cheat_code_input.clear()


func _update_cheat_codes_button() -> void:
	if is_instance_valid(cheat_codes_button):
		cheat_codes_button.text = "CHEAT CODES: ON" if cheat_codes_enabled else "CHEAT CODES: OFF"



func _build_city_properties() -> void:
	var property_data: Array[Dictionary] = [
		{"name": "GULSHAN SKY RESIDENCE", "kind": "LUXURY APARTMENT", "position": Vector3(-232.0, 0.0, 142.0), "facade": Color(0.54, 0.61, 0.66), "accent": Color(0.18, 0.42, 0.52)},
		{"name": "RIVERFRONT VILLA", "kind": "WATERFRONT HOUSE", "position": Vector3(236.0, 0.0, -142.0), "facade": Color(0.72, 0.64, 0.49), "accent": Color(0.20, 0.39, 0.32)},
		{"name": "MOTIJHEEL BUSINESS LOFT", "kind": "COMMERCIAL SUITE", "position": Vector3(236.0, 0.0, 142.0), "facade": Color(0.48, 0.52, 0.59), "accent": Color(0.12, 0.25, 0.38)}
	]
	for index in range(property_data.size()):
		var data: Dictionary = property_data[index]
		var root := Node3D.new()
		root.name = "Property_" + str(index + 1)
		root.position = data["position"]
		add_child(root)
		property_nodes.append(root)
		var facade: Color = data["facade"]
		var accent: Color = data["accent"]
		_city_solid_box(root, Vector3(24.0, 0.32, 20.0), Vector3(0.0, 0.16, 0.0), Color(0.22, 0.25, 0.27))
		_city_solid_box(root, Vector3(18.0, 9.0, 13.0), Vector3(0.0, 4.8, -1.0), facade)
		_city_box(root, Vector3(19.0, 0.42, 14.0), Vector3(0.0, 9.45, -1.0), accent)
		_city_box(root, Vector3(13.8, 5.2, 0.18), Vector3(0.0, 4.7, 5.62), Color(0.10, 0.25, 0.31))
		for x in [-6.0, -3.0, 0.0, 3.0, 6.0]:
			_city_box(root, Vector3(0.12, 5.3, 0.24), Vector3(x, 4.7, 5.78), Color(0.72, 0.78, 0.80))
		for y in [2.2, 4.7, 7.2]:
			_city_box(root, Vector3(13.9, 0.12, 0.24), Vector3(0.0, y, 5.78), Color(0.72, 0.78, 0.80))
		_city_box(root, Vector3(2.0, 3.0, 0.30), Vector3(0.0, 1.8, 5.92), Color(0.08, 0.13, 0.17))
		for side in [-1.0, 1.0]:
			for floor in range(1, 4):
				_city_box(root, Vector3(0.18, 1.55, 2.2), Vector3(side * 9.12, 1.9 + float(floor - 1) * 2.25, -1.2), Color(0.12, 0.29, 0.36))
				_city_box(root, Vector3(0.34, 0.12, 2.5), Vector3(side * 9.32, 1.08 + float(floor) * 2.25, -1.2), Color(0.72, 0.75, 0.76))
			_city_box(root, Vector3(0.24, 8.6, 0.32), Vector3(side * 8.85, 4.7, 5.2), accent)
			_city_box(root, Vector3(3.0, 0.55, 2.4), Vector3(side * 8.7, 0.48, 8.0), Color(0.16, 0.24, 0.18))
			var canopy := MeshInstance3D.new()
			var canopy_mesh := SphereMesh.new()
			canopy_mesh.radius = 1.05
			canopy_mesh.height = 1.8
			canopy.mesh = canopy_mesh
			canopy.position = Vector3(side * 8.7, 1.65, 8.0)
			canopy.material_override = _city_material(Color(0.14, 0.34, 0.20))
			root.add_child(canopy)
		var entrance_light := OmniLight3D.new()
		entrance_light.position = Vector3(0.0, 5.0, 7.0)
		entrance_light.light_color = Color(0.72, 0.88, 1.0)
		entrance_light.light_energy = 1.2
		entrance_light.omni_range = 11.0
		root.add_child(entrance_light)
		var sign := Label3D.new()
		sign.text = String(data["name"]) + "\\n" + String(data["kind"])
		sign.position = Vector3(0.0, 10.7, 5.8)
		sign.font_size = 34
		sign.pixel_size = 0.012
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = Color(0.55, 0.92, 1.0)
		root.add_child(sign)
		_apply_property_upgrade_visual(index)


func _apply_property_upgrade_visual(index: int) -> void:
	if index < 0 or index >= property_nodes.size():
		return
	var root := property_nodes[index]
	var target_level := int(property_portfolio.get_property_info(index).get("upgrade_level", 0))
	for level in range(property_visual_upgrade_levels[index] + 1, target_level + 1):
		if level == 1:
			# Renovation I: premium rooftop solar array and brushed-metal roof edging.
			for panel_index in range(4):
				_city_box(root, Vector3(2.8, 0.12, 1.7), Vector3(-5.1 + float(panel_index % 2) * 3.4, 9.82, -3.2 + float(panel_index / 2) * 2.2), Color(0.08, 0.18, 0.28))
			_city_box(root, Vector3(18.4, 0.22, 0.16), Vector3(0.0, 9.78, -7.55), Color(0.72, 0.78, 0.80))
		elif level == 2:
			# Renovation II: illuminated forecourt, upgraded glazing and premium landscaping.
			for side in [-1.0, 1.0]:
				var bollard := OmniLight3D.new()
				bollard.position = Vector3(side * 7.5, 1.1, 9.0)
				bollard.light_color = Color(0.72, 0.88, 1.0)
				bollard.light_energy = 0.65
				bollard.omni_range = 6.0
				root.add_child(bollard)
				_city_box(root, Vector3(0.24, 1.1, 0.24), Vector3(side * 7.5, 0.55, 9.0), Color(0.72, 0.78, 0.80))
			_city_box(root, Vector3(15.0, 0.18, 2.2), Vector3(0.0, 8.4, 6.9), Color(0.12, 0.25, 0.31))
		else:
			# Renovation III: glass penthouse lounge and landscaped rooftop deck.
			_city_box(root, Vector3(8.0, 2.2, 5.0), Vector3(0.0, 10.8, -1.0), Color(0.16, 0.34, 0.42))
			_city_box(root, Vector3(8.2, 0.16, 5.2), Vector3(0.0, 12.0, -1.0), Color(0.72, 0.78, 0.80))
			for x in [-3.8, -1.9, 0.0, 1.9, 3.8]:
				_city_box(root, Vector3(0.10, 2.0, 0.12), Vector3(x, 10.8, 1.55), Color(0.72, 0.78, 0.80))
			var rooftop_tree := MeshInstance3D.new()
			var rooftop_mesh := SphereMesh.new()
			rooftop_mesh.radius = 0.8
			rooftop_mesh.height = 1.4
			rooftop_tree.mesh = rooftop_mesh
			rooftop_tree.position = Vector3(6.0, 10.8, -4.0)
			rooftop_tree.material_override = _city_material(Color(0.14, 0.38, 0.22))
			root.add_child(rooftop_tree)
		property_visual_upgrade_levels[index] = target_level


func _build_city_institutions() -> void:
	# Distinct civic landmarks use the same PBR material pipeline as the city core.
	var hospital := Node3D.new()
	hospital.name = "Dhaka_Central_Medical_Centre"
	hospital.position = Vector3(-155.0, 0.0, -155.0)
	add_child(hospital)
	institution_nodes.append(hospital)
	_city_solid_box(hospital, Vector3(46.0, 0.28, 34.0), Vector3(0.0, 0.14, 0.0), Color(0.24, 0.29, 0.32))
	_city_solid_box(hospital, Vector3(34.0, 14.0, 23.0), Vector3(0.0, 7.2, -2.0), Color(0.78, 0.82, 0.82))
	_city_box(hospital, Vector3(35.0, 0.48, 24.0), Vector3(0.0, 14.45, -2.0), Color(0.12, 0.34, 0.48))
	for floor in range(4):
		for x in range(-14, 15, 4):
			_city_box(hospital, Vector3(2.4, 1.65, 0.16), Vector3(float(x), 2.2 + float(floor) * 3.0, 9.62), Color(0.12, 0.36, 0.48))
			_city_box(hospital, Vector3(0.10, 1.78, 0.20), Vector3(float(x) + 1.25, 2.2 + float(floor) * 3.0, 9.72), Color(0.78, 0.84, 0.86))
	_city_box(hospital, Vector3(18.0, 0.38, 5.0), Vector3(0.0, 4.3, 14.5), Color(0.10, 0.34, 0.48))
	_city_box(hospital, Vector3(16.0, 0.16, 5.2), Vector3(0.0, 6.8, 14.5), Color(0.86, 0.89, 0.88))
	_city_box(hospital, Vector3(0.55, 3.0, 0.55), Vector3(0.0, 17.0, 9.0), Color(0.82, 0.10, 0.12))
	_city_box(hospital, Vector3(3.0, 0.55, 0.55), Vector3(0.0, 17.0, 9.0), Color(0.82, 0.10, 0.12))
	var hospital_sign := Label3D.new()
	hospital_sign.text = "DHAKA CENTRAL MEDICAL CENTRE"
	hospital_sign.position = Vector3(0.0, 16.0, 10.2)
	hospital_sign.font_size = 38
	hospital_sign.pixel_size = 0.012
	hospital_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hospital_sign.modulate = Color(0.45, 0.92, 1.0)
	hospital.add_child(hospital_sign)
	# Rooftop H marker and perimeter lights make the medical landing area readable at a distance.
	_city_box(hospital, Vector3(10.0, 0.16, 10.0), Vector3(0.0, 14.85, -2.0), Color(0.20, 0.24, 0.27))
	_city_box(hospital, Vector3(0.6, 0.10, 4.8), Vector3(0.0, 15.0, -2.0), Color(0.86, 0.88, 0.88))
	_city_box(hospital, Vector3(4.8, 0.10, 0.6), Vector3(0.0, 15.0, -2.0), Color(0.86, 0.88, 0.88))
	for side in [-1.0, 1.0]:
		var landing_light := OmniLight3D.new()
		landing_light.position = Vector3(side * 5.5, 15.2, -7.0)
		landing_light.light_color = Color(0.25, 0.85, 1.0)
		landing_light.light_energy = 0.8
		landing_light.omni_range = 5.0
		hospital.add_child(landing_light)

	var police := Node3D.new()
	police.name = "Dhaka_Metropolitan_Police_HQ"
	police.position = Vector3(0.0, 0.0, -252.0)
	add_child(police)
	institution_nodes.append(police)
	_city_solid_box(police, Vector3(42.0, 0.28, 30.0), Vector3(0.0, 0.14, 0.0), Color(0.22, 0.26, 0.29))
	_city_solid_box(police, Vector3(31.0, 12.0, 21.0), Vector3(0.0, 6.2, -1.5), Color(0.48, 0.56, 0.62))
	_city_box(police, Vector3(32.0, 0.52, 22.0), Vector3(0.0, 12.45, -1.5), Color(0.06, 0.18, 0.32))
	_city_box(police, Vector3(18.0, 5.4, 0.18), Vector3(0.0, 7.4, 9.15), Color(0.08, 0.22, 0.34))
	for x in [-12.0, -6.0, 0.0, 6.0, 12.0]:
		_city_box(police, Vector3(0.32, 7.0, 0.42), Vector3(x, 4.2, 10.2), Color(0.80, 0.84, 0.85))
		_city_box(police, Vector3(2.6, 2.4, 0.16), Vector3(x, 8.1, 9.5), Color(0.12, 0.30, 0.42))
		_city_box(police, Vector3(2.0, 0.25, 0.22), Vector3(x, 1.2, 10.3), Color(0.80, 0.84, 0.85))
	_city_box(police, Vector3(15.0, 0.22, 5.0), Vector3(0.0, 0.22, 15.5), Color(0.16, 0.19, 0.21))
	var police_sign := Label3D.new()
	police_sign.text = "DHAKA METROPOLITAN POLICE"
	police_sign.position = Vector3(0.0, 14.0, 9.0)
	police_sign.font_size = 36
	police_sign.pixel_size = 0.012
	police_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	police_sign.modulate = Color(0.55, 0.82, 1.0)
	police.add_child(police_sign)
	for side in [-1.0, 1.0]:
		_city_box(police, Vector3(5.0, 0.18, 0.18), Vector3(side * 4.0, 1.2, 15.0), Color(0.82, 0.85, 0.86))
		var blue_beacon := OmniLight3D.new()
		blue_beacon.position = Vector3(side * 12.0, 1.0, 14.0)
		blue_beacon.light_color = Color(0.05, 0.22, 1.0)
		blue_beacon.light_energy = 0.7
		blue_beacon.omni_range = 5.0
		police.add_child(blue_beacon)

	var fire := Node3D.new()
	fire.name = "Dhaka_Fire_And_Rescue_Station"
	fire.position = Vector3(165.0, 0.0, 250.0)
	add_child(fire)
	var fire_position := fire.global_position
	service_station_positions.append(fire_position)
	_city_solid_box(fire, Vector3(44.0, 0.28, 30.0), Vector3(0.0, 0.14, 0.0), Color(0.22, 0.25, 0.27))
	_city_solid_box(fire, Vector3(34.0, 10.0, 20.0), Vector3(0.0, 5.2, -1.0), Color(0.66, 0.68, 0.67))
	_city_box(fire, Vector3(35.0, 0.48, 21.0), Vector3(0.0, 10.45, -1.0), Color(0.62, 0.10, 0.08))
	for bay_x in [-9.0, 9.0]:
		_city_box(fire, Vector3(10.0, 6.2, 0.22), Vector3(bay_x, 3.6, 9.2), Color(0.10, 0.16, 0.19))
		_city_box(fire, Vector3(9.5, 5.7, 0.18), Vector3(bay_x, 3.5, 9.4), Color(0.42, 0.48, 0.50))
		for stripe in range(6):
			_city_box(fire, Vector3(0.12, 5.6, 0.22), Vector3(bay_x - 4.0 + float(stripe) * 1.6, 3.5, 9.55), Color(0.70, 0.73, 0.73))
	_city_box(fire, Vector3(36.0, 0.30, 2.8), Vector3(0.0, 8.2, 10.5), Color(0.78, 0.08, 0.06))
	var fire_sign := Label3D.new()
	fire_sign.text = "FIRE  •  RESCUE  •  AMBULANCE"
	fire_sign.position = Vector3(0.0, 12.0, 8.8)
	fire_sign.font_size = 34
	fire_sign.pixel_size = 0.012
	fire_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	fire_sign.modulate = Color(1.0, 0.52, 0.34)
	fire.add_child(fire_sign)
	var tower := Node3D.new()
	tower.name = "Fire_Station_Siren_Tower"
	tower.position = Vector3(15.0, 10.0, -8.0)
	fire.add_child(tower)
	_city_box(tower, Vector3(1.0, 10.0, 1.0), Vector3(0.0, 5.0, 0.0), Color(0.52, 0.55, 0.57))
	var siren_light := OmniLight3D.new()
	siren_light.position = Vector3(0.0, 10.5, 0.0)
	siren_light.light_color = Color(1.0, 0.10, 0.04)
	siren_light.light_energy = 0.8
	siren_light.omni_range = 9.0
	tower.add_child(siren_light)


func _build_city_bank() -> void:
	bank_node = Node3D.new()
	bank_node.name = "Dhaka_Commercial_Bank"
	bank_node.position = Vector3(0.0, 0.0, 145.0)
	add_child(bank_node)
	_city_solid_box(bank_node, Vector3(36.0, 0.28, 28.0), Vector3(0.0, 0.14, 0.0), Color(0.22, 0.25, 0.28))
	_city_solid_box(bank_node, Vector3(28.0, 12.0, 20.0), Vector3(0.0, 6.2, -1.0), Color(0.56, 0.61, 0.65))
	_city_box(bank_node, Vector3(29.0, 0.52, 21.0), Vector3(0.0, 12.45, -1.0), Color(0.06, 0.18, 0.28))
	_city_box(bank_node, Vector3(22.0, 6.2, 0.18), Vector3(0.0, 6.8, 8.85), Color(0.08, 0.26, 0.34))
	for x in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		_city_box(bank_node, Vector3(0.14, 6.2, 0.22), Vector3(x, 6.8, 8.98), Color(0.78, 0.82, 0.84))
	for y in [4.0, 7.0, 10.0]:
		_city_box(bank_node, Vector3(22.0, 0.12, 0.22), Vector3(0.0, y, 8.98), Color(0.78, 0.82, 0.84))
	for side in [-1.0, 1.0]:
		_city_box(bank_node, Vector3(0.7, 8.0, 0.7), Vector3(side * 12.2, 4.2, 9.3), Color(0.80, 0.83, 0.84))
	_city_box(bank_node, Vector3(7.0, 0.32, 5.0), Vector3(0.0, 0.28, 14.0), Color(0.13, 0.16, 0.19))
	_city_box(bank_node, Vector3(8.0, 0.38, 2.2), Vector3(0.0, 9.5, 10.2), Color(0.06, 0.20, 0.29))
	var bank_sign := Label3D.new()
	bank_sign.text = "DHAKA COMMERCIAL BANK"
	bank_sign.position = Vector3(0.0, 10.0, 10.4)
	bank_sign.font_size = 38
	bank_sign.pixel_size = 0.012
	bank_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bank_sign.modulate = Color(0.48, 0.88, 1.0)
	bank_node.add_child(bank_sign)
	# Two ATM kiosks sit beside the main entrance for quick account access.
	for side in [-1.0, 1.0]:
		_city_box(bank_node, Vector3(1.35, 2.2, 0.9), Vector3(side * 5.5, 1.2, 11.2), Color(0.07, 0.11, 0.14))
		_city_box(bank_node, Vector3(0.9, 0.75, 0.08), Vector3(side * 5.5, 1.45, 11.68), Color(0.10, 0.55, 0.65))
		_city_box(bank_node, Vector3(0.52, 0.12, 0.08), Vector3(side * 5.5, 0.88, 11.68), Color(0.82, 0.84, 0.82))
	var bank_light := OmniLight3D.new()
	bank_light.position = Vector3(0.0, 5.0, 12.0)
	bank_light.light_color = Color(0.58, 0.82, 1.0)
	bank_light.light_energy = 1.0
	bank_light.omni_range = 12.0
	bank_node.add_child(bank_light)


func _build_city_races() -> void:
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 3.2
	ring_mesh.bottom_radius = 3.2
	ring_mesh.height = 0.16
	var ring_material := _city_material(Color(0.08, 0.78, 1.0))
	ring_material.emission_enabled = true
	ring_material.emission = Color(0.02, 0.48, 0.9)
	ring_material.emission_energy_multiplier = 1.8
	for race_index in range(race_system.get_race_count()):
		var info: Dictionary = race_system.get_race_info(race_index)
		var start_position: Vector3 = info["start"]
		race_start_positions.append(start_position)
		var arch := Node3D.new()
		arch.name = "Race_Start_" + str(race_index + 1)
		arch.position = start_position
		add_child(arch)
		_city_box(arch, Vector3(0.55, 5.0, 0.55), Vector3(-5.2, 2.5, 0.0), Color(0.12, 0.20, 0.27))
		_city_box(arch, Vector3(0.55, 5.0, 0.55), Vector3(5.2, 2.5, 0.0), Color(0.12, 0.20, 0.27))
		_city_box(arch, Vector3(11.0, 0.65, 0.65), Vector3(0.0, 5.0, 0.0), Color(0.08, 0.42, 0.60))
		var start_label := Label3D.new()
		start_label.text = String(info["name"]) + "  •  START"
		start_label.position = Vector3(0.0, 6.1, 0.0)
		start_label.font_size = 34
		start_label.pixel_size = 0.012
		start_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		start_label.modulate = Color(0.40, 0.92, 1.0)
		arch.add_child(start_label)
		var route: Array = info["checkpoints"]
		var markers: Array[MeshInstance3D] = []
		for checkpoint_index in range(route.size()):
			var marker := MeshInstance3D.new()
			marker.name = "Race_%02d_Checkpoint_%02d" % [race_index + 1, checkpoint_index + 1]
			marker.mesh = ring_mesh
			marker.material_override = ring_material
			marker.position = Vector3(route[checkpoint_index].x, 0.22, route[checkpoint_index].z)
			marker.visible = false
			add_child(marker)
			markers.append(marker)
		race_markers_by_race.append(markers)


func _build_city_collectibles() -> void:
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.62
	coin_mesh.bottom_radius = 0.62
	coin_mesh.height = 0.16
	var coin_material := _city_material(Color(0.95, 0.68, 0.18))
	coin_material.metallic = 0.82
	coin_material.roughness = 0.22
	coin_material.emission_enabled = true
	coin_material.emission = Color(0.65, 0.30, 0.035)
	coin_material.emission_energy_multiplier = 0.8
	for index in range(collectible_system.get_count()):
		var root := Node3D.new()
		root.name = "Dhaka_Heritage_Token_%02d" % (index + 1)
		var location: Vector3 = collectible_system.get_location(index)
		root.position = location + Vector3(0.0, 1.15, 0.0)
		add_child(root)
		var coin := MeshInstance3D.new()
		coin.mesh = coin_mesh
		coin.rotation.x = PI * 0.5
		coin.material_override = coin_material
		root.add_child(coin)
		var core := MeshInstance3D.new()
		var core_mesh := SphereMesh.new()
		core_mesh.radius = 0.22
		core_mesh.height = 0.44
		core.mesh = core_mesh
		core.material_override = _city_material(Color(1.0, 0.88, 0.48))
		root.add_child(core)
		var token_label := Label3D.new()
		token_label.text = "DV"
		token_label.position = Vector3(0.0, 0.0, -0.10)
		token_label.font_size = 24
		token_label.pixel_size = 0.008
		token_label.modulate = Color(0.22, 0.15, 0.05)
		root.add_child(token_label)
		var glow := OmniLight3D.new()
		glow.position = Vector3(0.0, 0.0, 0.0)
		glow.light_color = Color(1.0, 0.66, 0.20)
		glow.light_energy = 0.55
		glow.omni_range = 4.5
		root.add_child(glow)
		root.visible = not collectible_system.is_collected(index)
		collectible_nodes.append(root)


func _build_city_businesses() -> void:
	var business_data: Array[Dictionary] = [
		{"name":"RIVERPORT COURIER DEPOT","kind":"LOGISTICS COMPANY","position":Vector3(-60.0,0.0,245.0),"facade":Color(0.56,0.58,0.56),"accent":Color(0.12,0.34,0.48),"type":0},
		{"name":"VELOCITY PERFORMANCE WORKSHOP","kind":"AUTOMOTIVE BUSINESS","position":Vector3(-235.0,0.0,-142.0),"facade":Color(0.48,0.52,0.55),"accent":Color(0.72,0.22,0.08),"type":1},
		{"name":"METRO CORNER MARKET","kind":"RETAIL BUSINESS","position":Vector3(80.0,0.0,145.0),"facade":Color(0.68,0.64,0.54),"accent":Color(0.12,0.42,0.30),"type":2}
	]
	for index in range(business_data.size()):
		var data: Dictionary = business_data[index]
		var root := Node3D.new()
		root.name = "Business_" + str(index + 1)
		root.position = data["position"]
		add_child(root)
		business_nodes.append(root)
		var facade: Color = data["facade"]
		var accent: Color = data["accent"]
		if int(data["type"]) == 0:
			_city_solid_box(root,Vector3(30.0,0.28,24.0),Vector3(0.0,0.14,0.0),Color(0.22,0.25,0.27))
			_city_solid_box(root,Vector3(24.0,9.0,17.0),Vector3(0.0,4.8,-1.0),facade)
			_city_box(root,Vector3(25.0,0.42,18.0),Vector3(0.0,9.45,-1.0),accent)
			for bay_x in [-7.0,7.0]:
				_city_box(root,Vector3(8.5,5.8,0.18),Vector3(bay_x,3.4,7.65),Color(0.08,0.13,0.17))
				_city_box(root,Vector3(8.0,5.3,0.16),Vector3(bay_x,3.3,7.82),Color(0.38,0.43,0.45))
				for stripe in range(5):
					_city_box(root,Vector3(0.12,5.1,0.18),Vector3(bay_x-3.2+float(stripe)*1.6,3.3,7.94),Color(0.78,0.80,0.78))
			for crate_index in range(4):
				_city_box(root,Vector3(1.2,1.1,1.2),Vector3(-10.0+float(crate_index)*2.0,0.65,11.0),Color(0.48,0.32,0.18))
		elif int(data["type"]) == 1:
			_city_solid_box(root,Vector3(30.0,0.28,24.0),Vector3(0.0,0.14,0.0),Color(0.22,0.25,0.27))
			_city_solid_box(root,Vector3(24.0,9.0,17.0),Vector3(0.0,4.8,-1.0),facade)
			_city_box(root,Vector3(25.0,0.42,18.0),Vector3(0.0,9.45,-1.0),accent)
			for bay_x in [-7.0,7.0]:
				_city_box(root,Vector3(9.0,6.0,0.18),Vector3(bay_x,3.5,7.7),Color(0.07,0.10,0.13))
				_city_box(root,Vector3(8.4,5.4,0.12),Vector3(bay_x,3.5,7.88),Color(0.22,0.26,0.29))
				_city_box(root,Vector3(0.20,6.2,0.22),Vector3(bay_x-4.4,3.5,7.98),Color(0.85,0.86,0.84))
				_city_box(root,Vector3(0.20,6.2,0.22),Vector3(bay_x+4.4,3.5,7.98),Color(0.85,0.86,0.84))
				for lift_x in [-2.8,2.8]:
					_city_box(root,Vector3(0.18,2.6,0.18),Vector3(bay_x+lift_x,1.3,4.0),Color(0.75,0.76,0.73))
		else:
			_city_solid_box(root,Vector3(22.0,0.28,18.0),Vector3(0.0,0.14,0.0),Color(0.22,0.25,0.27))
			_city_solid_box(root,Vector3(17.0,7.0,12.0),Vector3(0.0,3.8,-1.0),facade)
			_city_box(root,Vector3(18.0,0.40,13.0),Vector3(0.0,7.45,-1.0),accent)
			_city_box(root,Vector3(13.0,4.2,0.16),Vector3(0.0,3.8,5.2),Color(0.08,0.28,0.32))
			for shelf_x in [-5.0,-2.5,0.0,2.5,5.0]:
				_city_box(root,Vector3(0.35,1.4,0.55),Vector3(shelf_x,1.5,2.0),Color(0.32,0.36,0.34))
				_city_box(root,Vector3(0.32,0.22,0.50),Vector3(shelf_x,2.25,2.0),Color(0.84,0.48,0.16))
		var sign := Label3D.new()
		sign.text = String(data["name"]) + "\\n" + String(data["kind"])
		sign.position = Vector3(0.0,11.0,8.4)
		sign.font_size = 32
		sign.pixel_size = 0.012
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.modulate = Color(0.52,0.92,1.0)
		root.add_child(sign)


func _build_city_property_interiors() -> void:
	var interior_positions: Array[Vector3] = [Vector3(1200.0,0.0,1200.0),Vector3(1280.0,0.0,1200.0),Vector3(1360.0,0.0,1200.0)]
	for index in range(interior_positions.size()):
		var root := Node3D.new()
		root.name = "Property_Interior_%02d" % (index + 1)
		root.position = interior_positions[index]
		add_child(root)
		property_interior_nodes.append(root)
		var wall_color := Color(0.68,0.70,0.69) if index == 0 else Color(0.78,0.70,0.56) if index == 1 else Color(0.48,0.54,0.60)
		var floor_color := Color(0.34,0.30,0.26) if index == 0 else Color(0.48,0.40,0.29) if index == 1 else Color(0.22,0.25,0.29)
		_city_solid_box(root,Vector3(18.0,0.32,16.0),Vector3(0.0,-0.16,0.0),floor_color)
		_city_solid_box(root,Vector3(18.0,0.25,16.0),Vector3(0.0,4.55,0.0),wall_color.darkened(0.12))
		_city_solid_box(root,Vector3(0.30,4.5,16.0),Vector3(-8.85,2.25,0.0),wall_color)
		_city_solid_box(root,Vector3(0.30,4.5,16.0),Vector3(8.85,2.25,0.0),wall_color)
		_city_solid_box(root,Vector3(18.0,4.5,0.30),Vector3(0.0,2.25,-7.85),wall_color)
		_city_solid_box(root,Vector3(6.4,4.5,0.30),Vector3(-5.8,2.25,7.85),wall_color)
		_city_solid_box(root,Vector3(6.4,4.5,0.30),Vector3(5.8,2.25,7.85),wall_color)
		# Wide front windows and a clear doorway create a walkable, enclosed room.
		_city_box(root,Vector3(5.4,2.5,0.12),Vector3(-5.7,2.7,-7.65),Color(0.12,0.28,0.34))
		_city_box(root,Vector3(5.4,2.5,0.12),Vector3(5.7,2.7,-7.65),Color(0.12,0.28,0.34))
		_city_box(root,Vector3(0.14,2.6,0.18),Vector3(0.0,2.7,-7.70),Color(0.78,0.82,0.82))
		if index == 0:
			# Apartment: lounge, media wall, compact kitchen and bedroom.
			_city_solid_box(root,Vector3(5.0,0.72,1.5),Vector3(-4.7,0.38,-1.0),Color(0.18,0.25,0.31))
			_city_box(root,Vector3(5.0,0.9,0.34),Vector3(-4.7,1.12,-1.58),Color(0.24,0.34,0.40))
			_city_box(root,Vector3(2.8,1.8,0.18),Vector3(0.0,1.65,-7.55),Color(0.06,0.08,0.10))
			_city_solid_box(root,Vector3(4.5,0.8,2.8),Vector3(5.1,0.42,3.7),Color(0.55,0.52,0.47))
			_city_box(root,Vector3(4.2,0.22,2.5),Vector3(5.1,0.95,3.7),Color(0.82,0.82,0.76))
			_city_box(root,Vector3(4.2,1.0,0.3),Vector3(5.1,1.35,2.35),Color(0.72,0.74,0.70))
			_city_solid_box(root,Vector3(5.0,0.9,1.0),Vector3(4.8,0.48,-4.2),Color(0.30,0.32,0.30))
		elif index == 1:
			# Villa: premium sectional seating, dining table, bedroom and warm feature wall.
			_city_solid_box(root,Vector3(6.0,0.78,1.7),Vector3(-4.4,0.42,-1.6),Color(0.36,0.27,0.19))
			_city_box(root,Vector3(6.0,1.0,0.30),Vector3(-4.4,1.18,-2.28),Color(0.55,0.42,0.29))
			_city_solid_box(root,Vector3(4.2,0.30,2.2),Vector3(3.5,1.0,-2.6),Color(0.30,0.21,0.14))
			for chair_x in [1.0,6.0]:
				_city_solid_box(root,Vector3(1.0,0.8,1.0),Vector3(chair_x,0.4,-2.6),Color(0.55,0.42,0.29))
			_city_solid_box(root,Vector3(4.5,0.7,3.0),Vector3(5.0,0.35,4.1),Color(0.64,0.60,0.52))
			_city_box(root,Vector3(4.2,0.18,2.7),Vector3(5.0,0.82,4.1),Color(0.92,0.88,0.78))
			_city_box(root,Vector3(7.0,2.5,0.18),Vector3(0.0,2.0,-7.5),Color(0.26,0.31,0.29))
		else:
			# Business loft: conference table, executive desk, workstations and server rack.
			_city_solid_box(root,Vector3(7.0,0.65,2.4),Vector3(0.0,0.35,0.0),Color(0.20,0.24,0.28))
			_city_box(root,Vector3(6.6,0.12,2.1),Vector3(0.0,0.76,0.0),Color(0.52,0.42,0.29))
			for chair_x in [-5.0,-2.5,2.5,5.0]:
				_city_solid_box(root,Vector3(1.0,0.9,1.0),Vector3(chair_x,0.45,2.0),Color(0.12,0.16,0.20))
			_city_solid_box(root,Vector3(4.0,0.8,1.4),Vector3(-5.5,0.4,-5.0),Color(0.25,0.29,0.31))
			for rack_index in range(3):
				_city_box(root,Vector3(1.2,3.2,1.0),Vector3(6.4,1.6,-5.2+float(rack_index)*2.4),Color(0.08,0.12,0.17))
				_city_box(root,Vector3(0.8,0.12,0.08),Vector3(6.4,2.2,-5.7+float(rack_index)*2.4),Color(0.10,0.75,0.88))
		# Three independently walkable storeys share a central elevator core. The existing
		# ground-floor ceiling becomes the second-floor slab; upper slabs and perimeter
		# walls are authored with collision, not decorative-only meshes.
		var floor_heights: Array[float] = [0.0, 4.72, 9.22]
		for floor_index in range(3):
			var floor_root := Node3D.new()
			floor_root.name = "Floor_%02d" % (floor_index + 1)
			floor_root.position.y = floor_heights[floor_index]
			root.add_child(floor_root)
			if floor_index > 0:
				_city_solid_box(floor_root, Vector3(18.0,0.25,16.0), Vector3(0.0,-0.14,0.0), floor_color.lightened(0.12))
				_city_solid_box(floor_root, Vector3(0.30,4.5,16.0), Vector3(-8.85,2.25,0.0), wall_color)
				_city_solid_box(floor_root, Vector3(0.30,4.5,16.0), Vector3(8.85,2.25,0.0), wall_color)
				_city_solid_box(floor_root, Vector3(18.0,4.5,0.30), Vector3(0.0,2.25,-7.85), wall_color)
				_city_solid_box(floor_root, Vector3(6.4,4.5,0.30), Vector3(-5.8,2.25,7.85), wall_color)
				_city_solid_box(floor_root, Vector3(6.4,4.5,0.30), Vector3(5.8,2.25,7.85), wall_color)
				var floor_label := Label3D.new()
				floor_label.name = "Floor_Number_Sign"
				floor_label.text = "FLOOR %d  •  %s" % [floor_index + 1, "RESIDENCE" if index < 2 else "OFFICE"]
				floor_label.position = Vector3(0.0,3.2,-7.35)
				floor_label.font_size = 20
				floor_label.pixel_size = 0.009
				floor_label.modulate = Color(0.55,0.88,1.0)
				floor_root.add_child(floor_label)
			# A visible elevator core and landing marker are present on every storey.
			var elevator_frame := Node3D.new()
			elevator_frame.name = "Elevator_Core_Floor_%02d" % (floor_index + 1)
			elevator_frame.position = Vector3(-6.5,0.0,4.8)
			floor_root.add_child(elevator_frame)
			_city_solid_box(elevator_frame, Vector3(2.0,3.9,0.18), Vector3(0.0,1.95,-0.95), Color(0.16,0.22,0.27))
			_city_box(elevator_frame, Vector3(1.25,2.7,0.08), Vector3(0.0,1.85,-0.83), Color(0.08,0.28,0.34))
			var elevator_indicator := Label3D.new()
			elevator_indicator.text = "LIFT  %d / 3" % (floor_index + 1)
			elevator_indicator.position = Vector3(0.0,3.45,-0.72)
			elevator_indicator.font_size = 16
			elevator_indicator.pixel_size = 0.008
			elevator_frame.add_child(elevator_indicator)
			var floor_light := OmniLight3D.new()
			floor_light.position = Vector3(0.0,3.6,0.0)
			floor_light.light_color = Color(1.0,0.84,0.66) if index != 2 else Color(0.66,0.82,1.0)
			floor_light.light_energy = 1.15
			floor_light.omni_range = 15.0
			floor_root.add_child(floor_light)
		var interior_light := OmniLight3D.new()
		interior_light.position = Vector3(0.0,3.7,0.0)
		interior_light.light_color = Color(1.0,0.84,0.66) if index != 2 else Color(0.66,0.82,1.0)
		interior_light.light_energy = 1.4
		interior_light.omni_range = 18.0
		root.add_child(interior_light)
		var interior_sign := Label3D.new()
		interior_sign.text = String(property_portfolio.get_property_info(index).get("name","PROPERTY"))
		interior_sign.position = Vector3(0.0,3.2,-7.4)
		interior_sign.font_size = 24
		interior_sign.pixel_size = 0.009
		interior_sign.modulate = Color(0.55,0.88,1.0)
		root.add_child(interior_sign)


func _build_city_facilities() -> void:
	var hotel := Node3D.new()
	hotel.name = "Dhaka_Grand_Hotel"
	hotel.position = Vector3(155.0,0.0,-235.0)
	add_child(hotel)
	facility_nodes.append(hotel)
	_city_solid_box(hotel,Vector3(34.0,0.30,28.0),Vector3(0.0,0.15,0.0),Color(0.22,0.25,0.27))
	_city_solid_box(hotel,Vector3(24.0,20.0,19.0),Vector3(0.0,10.2,-1.0),Color(0.62,0.60,0.54))
	_city_box(hotel,Vector3(25.0,0.55,20.0),Vector3(0.0,20.45,-1.0),Color(0.12,0.24,0.32))
	for floor in range(5):
		for x in [-9.0,-4.5,0.0,4.5,9.0]:
			_city_box(hotel,Vector3(2.6,2.0,0.16),Vector3(x,2.6+float(floor)*3.5,8.62),Color(0.10,0.28,0.37))
			_city_box(hotel,Vector3(0.12,2.1,0.20),Vector3(x+1.35,2.6+float(floor)*3.5,8.72),Color(0.82,0.82,0.76))
		_city_box(hotel,Vector3(24.0,0.14,1.5),Vector3(0.0,1.2+float(floor)*3.5,9.3),Color(0.72,0.68,0.58))
	_city_box(hotel,Vector3(13.0,0.35,5.0),Vector3(0.0,3.0,13.0),Color(0.10,0.18,0.23))
	_city_box(hotel,Vector3(12.0,0.20,5.2),Vector3(0.0,5.5,13.0),Color(0.72,0.66,0.52))
	var hotel_sign := Label3D.new()
	hotel_sign.text = "DHAKA GRAND HOTEL  •  5 STAR"
	hotel_sign.position = Vector3(0.0,22.2,8.8)
	hotel_sign.font_size = 36
	hotel_sign.pixel_size = 0.012
	hotel_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hotel_sign.modulate = Color(1.0,0.82,0.46)
	hotel.add_child(hotel_sign)
	var hotel_light := OmniLight3D.new()
	hotel_light.position = Vector3(0.0,4.0,12.0)
	hotel_light.light_color = Color(1.0,0.78,0.46)
	hotel_light.light_energy = 1.2
	hotel_light.omni_range = 14.0
	hotel.add_child(hotel_light)

	var academy := Node3D.new()
	academy.name = "Dhaka_Driving_Academy"
	academy.position = Vector3(-155.0,0.0,245.0)
	add_child(academy)
	facility_nodes.append(academy)
	_city_solid_box(academy,Vector3(32.0,0.28,24.0),Vector3(0.0,0.14,0.0),Color(0.22,0.25,0.27))
	_city_solid_box(academy,Vector3(24.0,8.0,16.0),Vector3(0.0,4.2,-1.0),Color(0.64,0.68,0.68))
	_city_box(academy,Vector3(25.0,0.45,17.0),Vector3(0.0,8.45,-1.0),Color(0.12,0.34,0.44))
	_city_box(academy,Vector3(15.0,4.0,0.16),Vector3(0.0,4.2,7.1),Color(0.08,0.25,0.31))
	for x in [-6.0,-2.0,2.0,6.0]:
		_city_box(academy,Vector3(0.12,4.2,0.20),Vector3(x,4.2,7.25),Color(0.82,0.84,0.82))
	var academy_sign := Label3D.new()
	academy_sign.text = "DHAKA DRIVING ACADEMY"
	academy_sign.position = Vector3(0.0,10.2,7.5)
	academy_sign.font_size = 34
	academy_sign.pixel_size = 0.012
	academy_sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	academy_sign.modulate = Color(0.48,0.90,1.0)
	academy.add_child(academy_sign)
	# A compact training pad with slalom cones and a marked braking lane.
	_city_box(academy,Vector3(38.0,0.16,22.0),Vector3(0.0,0.08,20.0),Color(0.26,0.29,0.30))
	for cone_index in range(6):
		var cone := MeshInstance3D.new()
		var cone_mesh := CylinderMesh.new()
		cone_mesh.top_radius = 0.08
		cone_mesh.bottom_radius = 0.38
		cone_mesh.height = 0.9
		cone.mesh = cone_mesh
		cone.position = Vector3(-12.0+float(cone_index)*4.8,0.53,14.0+float(cone_index%2)*9.0)
		cone.material_override = _city_material(Color(0.96,0.36,0.08))
		academy.add_child(cone)
	for lane in [-1.0,1.0]:
		_city_box(academy,Vector3(0.14,0.04,20.0),Vector3(lane*15.0,0.18,20.0),Color(0.88,0.88,0.80))


func _build_city_buses() -> void:
	var body_colors: Array[Color] = [Color(0.08,0.34,0.52),Color(0.72,0.18,0.08),Color(0.12,0.42,0.28)]
	for index in range(public_transport_system.get_bus_count()):
		var info: Dictionary = public_transport_system.get_bus_info(index)
		var bus := Node3D.new()
		bus.name = "City_Bus_" + str(index + 1)
		bus.position = info["initial_position"]
		add_child(bus)
		city_bus_nodes.append(bus)
		var body_material := _city_material(body_colors[index])
		var glass_material := _city_material(Color(0.08,0.24,0.31))
		var trim_material := _city_material(Color(0.78,0.81,0.80))
		_city_box(bus,Vector3(3.0,2.7,9.6),Vector3(0.0,1.85,0.0),body_colors[index])
		_city_box(bus,Vector3(2.82,0.32,9.2),Vector3(0.0,0.38,0.0),Color(0.10,0.13,0.16))
		_city_box(bus,Vector3(2.82,0.16,9.3),Vector3(0.0,3.22,0.0),trim_material.albedo_color)
		# Continuous passenger glazing with individual metal mullions.
		for side in [-1.0,1.0]:
			for window_index in range(5):
				var z := -3.65 + float(window_index)*1.75
				_city_box(bus,Vector3(0.12,1.20,1.42),Vector3(side*1.53,2.42,z),glass_material.albedo_color)
				_city_box(bus,Vector3(0.16,1.28,0.10),Vector3(side*1.60,2.42,z+0.76),trim_material.albedo_color)
				_city_box(bus,Vector3(0.14,1.22,0.12),Vector3(side*1.60,2.42,z-0.78),trim_material.albedo_color)
		# Front windscreen, rear glass, destination display and mirrors.
		_city_box(bus,Vector3(2.35,1.35,0.12),Vector3(0.0,2.48,-4.88),glass_material.albedo_color)
		_city_box(bus,Vector3(2.35,1.15,0.12),Vector3(0.0,2.42,4.88),glass_material.albedo_color)
		_city_box(bus,Vector3(1.8,0.42,0.14),Vector3(0.0,3.0,-4.96),Color(0.04,0.08,0.11))
		var route_sign := Label3D.new()
		route_sign.text = String(info["route_name"])
		route_sign.position = Vector3(0.0,3.05,-5.02)
		route_sign.font_size = 20
		route_sign.pixel_size = 0.008
		route_sign.modulate = Color(0.55,0.95,1.0)
		bus.add_child(route_sign)
		for side in [-1.0,1.0]:
			for wheel_z in [-3.3,0.0,3.3]:
				var wheel := MeshInstance3D.new()
				var wheel_mesh := CylinderMesh.new()
				wheel_mesh.top_radius = 0.55
				wheel_mesh.bottom_radius = 0.55
				wheel_mesh.height = 0.34
				wheel.name = "Bus_Wheel"
				wheel.mesh = wheel_mesh
				wheel.rotation.z = PI*0.5
				wheel.position = Vector3(side*1.56,0.62,wheel_z)
				wheel.material_override = _city_material(Color(0.035,0.04,0.045))
				bus.add_child(wheel)
			_city_box(bus,Vector3(0.12,0.75,0.12),Vector3(side*1.68,2.75,-4.2),trim_material.albedo_color)
			var mirror := MeshInstance3D.new()
			var mirror_mesh := SphereMesh.new()
			mirror_mesh.radius = 0.22
			mirror_mesh.height = 0.38
			mirror.mesh = mirror_mesh
			mirror.position = Vector3(side*1.85,2.7,-4.5)
			mirror.material_override = trim_material
			bus.add_child(mirror)
		for light_x in [-0.95,0.95]:
			var headlight := OmniLight3D.new()
			headlight.position = Vector3(light_x,1.35,-4.95)
			headlight.light_color = Color(0.72,0.88,1.0)
			headlight.light_energy = 0.35
			headlight.omni_range = 5.0
			bus.add_child(headlight)
		_city_box(bus,Vector3(1.5,0.35,2.0),Vector3(0.0,3.42,1.0),Color(0.48,0.52,0.55))
		# Use the authored full-length city bus body; preserve animated wheels, route sign and lights.
		var authored_bus := _instantiate_world_asset("City_Bus", bus)
		if authored_bus != null:
			for old_bus_visual in bus.get_children():
				if old_bus_visual is MeshInstance3D and String(old_bus_visual.name) != "Bus_Wheel":
					old_bus_visual.visible = false


func _update_city_buses(delta: float) -> void:
	for index in range(city_bus_nodes.size()):
		var bus := city_bus_nodes[index]
		if not is_instance_valid(bus):
			continue
		var result: Dictionary = public_transport_system.advance(index,bus.global_position,delta)
		if result.is_empty():
			continue
		bus.global_position = result["position"]
		var direction: Vector3 = result["direction"]
		if direction.length_squared() > 0.01:
			bus.look_at(bus.global_position + direction,Vector3.UP)


func _build_city_service_stations() -> void:
	# Three compact, reusable roadside service points; all geometry is procedural.
	service_station_positions = [Vector3(-18.0, 0.0, 0.0), Vector3(18.0, 0.0, 0.0), Vector3(0.0, 0.0, 18.0)]
	for index in range(service_station_positions.size()):
		var station := Node3D.new()
		station.name = "ServiceStation_%02d" % (index + 1)
		station.position = service_station_positions[index]
		add_child(station)
		_city_box(station, Vector3(7.0, 0.28, 5.0), Vector3(0.0, 0.16, 0.0), Color(0.16, 0.19, 0.22))
		_city_box(station, Vector3(7.2, 0.18, 5.2), Vector3(0.0, 2.8, 0.0), Color(0.08, 0.28, 0.34))
		for x in [-3.0, 3.0]:
			for z in [-1.8, 1.8]:
				_city_box(station, Vector3(0.18, 2.7, 0.18), Vector3(x, 1.35, z), Color(0.72, 0.75, 0.78))
		for pump_x in [-1.65, 1.65]:
			_city_box(station, Vector3(0.72, 1.25, 0.62), Vector3(pump_x, 0.78, 0.0), Color(0.82, 0.84, 0.82))
			_city_box(station, Vector3(0.46, 0.22, 0.08), Vector3(pump_x, 1.08, -0.34), Color(0.08, 0.72, 0.82))
			_city_box(station, Vector3(0.12, 0.75, 0.12), Vector3(pump_x + 0.34, 0.35, -0.35), Color(0.035, 0.04, 0.045))
		_city_box(station, Vector3(2.0, 0.72, 0.16), Vector3(0.0, 3.45, -2.52), Color(0.04, 0.12, 0.16))
		var station_sign := Label3D.new()
		station_sign.text = "FUEL  •  REPAIR"
		station_sign.font_size = 28
		station_sign.pixel_size = 0.008
		station_sign.position = Vector3(0.0, 3.55, -2.62)
		station_sign.modulate = Color(0.35, 0.95, 1.0)
		station.add_child(station_sign)


func _get_reputation_discount_rate() -> float:
	if city_reputation >= 5:
		return 0.12
	if city_reputation >= 3:
		return 0.07
	if city_reputation >= 1:
		return 0.03
	return 0.0


func _get_shop_water_price() -> int:
	return maxi(1, int(ceil(20.0 * (1.0 - _get_reputation_discount_rate()))))


func _get_service_cost() -> int:
	var fuel_cost := int(ceil((100.0 - fuel_level) * 2.0))
	var chassis_repair_cost := int(ceil((100.0 - vehicle_condition) * 3.0))
	var component_quote: Dictionary = vehicle_damage_model.get_repair_quote()
	var repair_cost := chassis_repair_cost + int(component_quote.get("total", 0))
	var subtotal := fuel_cost + repair_cost
	return maxi(0, subtotal - int(floor(float(subtotal) * _get_reputation_discount_rate())))


func _cycle_fuel_grade() -> void:
	fuel_grade_index = (fuel_grade_index + 1) % vehicle_fuel_model.get_grade_count()
	fuel_grade_button.text = "FUEL: " + vehicle_fuel_model.get_grade_name(fuel_grade_index)
	status_label.text = "FUEL GRADE  •  %s selected" % vehicle_fuel_model.get_grade_name(fuel_grade_index)
	_save_game_settings()


func _refuel_vehicle() -> void:
	if not driving or absf(speed) >= 1.5:
		status_label.text = "REFUEL  •  Stop inside a fuel station first"
		return
	var station_distance := INF
	for station_position in service_station_positions:
		station_distance = minf(station_distance, car.global_position.distance_to(station_position))
	if station_distance >= 9.0:
		status_label.text = "REFUEL  •  Move beside a fuel pump"
		return
	var receipt: Dictionary = vehicle_fuel_model.purchase_refuel(fuel_level, cash_balance, fuel_grade_index, _get_reputation_discount_rate())
	if int(receipt.get("added", 0)) <= 0:
		status_label.text = "REFUEL  •  Tank full or insufficient cash"
		return
	fuel_level = float(receipt["fuel_after"])
	cash_balance = int(receipt["cash_after"])
	_refresh_wallet()
	_save_game_settings()
	status_label.text = "REFUELLED  •  %d%% added  •  %s  •  -$%d" % [int(receipt["added"]), vehicle_fuel_model.get_grade_name(fuel_grade_index), int(receipt["cost"])]


func _service_vehicle() -> void:
	if not driving:
		status_label.text = "SERVICE  •  Enter a vehicle first"
		return
	if vehicle_total_wreck:
		var recovery_cost := 180
		if cash_balance < recovery_cost:
			status_label.text = "RECOVERY  •  Tow costs $%d; wallet has $%d" % [recovery_cost, cash_balance]
			return
		var nearest_station := car.global_position
		var nearest_distance := INF
		for station_position in service_station_positions:
			var distance_to_station := car.global_position.distance_to(station_position)
			if distance_to_station < nearest_distance:
				nearest_distance = distance_to_station
				nearest_station = station_position
		cash_balance -= recovery_cost
		car.global_position = nearest_station + Vector3(0.0, 0.0, 4.0)
		car.velocity = Vector3.ZERO
		speed = 0.0
		fuel_level = 100.0
		vehicle_condition = 100.0
		vehicle_damage_model.reset()
		vehicle_door_jammed = false
		vehicle_door_detached = false
		if is_instance_valid(vehicle_door_pivot): vehicle_door_pivot.visible = true
		_set_vehicle_door_open(false)
		vehicle_total_wreck = false
		wreck_presentation_started = false
		if is_instance_valid(wreck_fire_light): wreck_fire_light.visible = false
		if is_instance_valid(wreck_fire_particles): wreck_fire_particles.emitting = false
		if is_instance_valid(wreck_blast_particles): wreck_blast_particles.emitting = false
		_update_vehicle_damage_visuals()
		_refresh_wallet()
		_save_game_settings()
		status_label.text = "RECOVERY COMPLETE  •  Vehicle towed and restored  •  -$%d" % recovery_cost
		return
	if absf(speed) >= 1.5:
		status_label.text = "SERVICE  •  Stop your vehicle first"
		return
	var station_distance := 99999.0
	for station_position in service_station_positions:
		station_distance = minf(station_distance, car.global_position.distance_to(station_position))
	if station_distance >= 9.0:
		status_label.text = "SERVICE  •  Park inside a marked service bay"
		return
	var fuel_subtotal := int(ceil((100.0 - fuel_level) * 2.0))
	var chassis_repair_subtotal := int(ceil((100.0 - vehicle_condition) * 3.0))
	var component_quote: Dictionary = vehicle_damage_model.get_repair_quote()
	var component_repair_subtotal := int(component_quote.get("total", 0))
	var repair_subtotal := chassis_repair_subtotal + component_repair_subtotal
	var damaged_part_count := (component_quote.get("parts", {}) as Dictionary).size()
	var discount_rate := _get_reputation_discount_rate()
	var fuel_bill := fuel_subtotal - int(floor(float(fuel_subtotal) * discount_rate))
	var repair_bill := repair_subtotal - int(floor(float(repair_subtotal) * discount_rate))
	var cost := fuel_bill + repair_bill
	if cost <= 0:
		status_label.text = "SERVICE  •  Fuel and vehicle condition are already full"
		return
	if cash_balance < cost:
		status_label.text = "SERVICE  •  Need $%d, wallet has $%d" % [cost, cash_balance]
		return
	cash_balance -= cost
	fuel_level = 100.0
	vehicle_condition = 100.0
	vehicle_damage_model.reset()
	vehicle_door_jammed = false
	vehicle_door_detached = false
	if is_instance_valid(vehicle_door_pivot): vehicle_door_pivot.visible = true
	_set_vehicle_door_open(false)
	vehicle_total_wreck = false
	wreck_presentation_started = false
	if is_instance_valid(wreck_fire_light): wreck_fire_light.visible = false
	if is_instance_valid(wreck_fire_particles): wreck_fire_particles.emitting = false
	if is_instance_valid(wreck_blast_particles): wreck_blast_particles.emitting = false
	_update_vehicle_damage_visuals()
	_refresh_wallet()
	if is_instance_valid(vehicle_status_label):
		vehicle_status_label.text = "FUEL 100%  •  CONDITION 100%"
	_save_game_settings()
	var discount_percent := int(round(discount_rate * 100.0))
	status_label.text = "SERVICE COMPLETE  •  Fuel $%d  +  Chassis $%d  +  %d parts $%d  •  %d%% REP DISCOUNT  •  Total -$%d" % [fuel_bill, chassis_repair_subtotal, damaged_part_count, component_repair_subtotal, discount_percent, cost]

func _get_wallet_text() -> String:
	return "WALLET  $%d    WATER x%d  SNACK x%d  REP %d/6" % [cash_balance, water_bottles, snack_bars, city_reputation]

func _refresh_wallet() -> void:
	if is_instance_valid(wallet_label):
		wallet_label.text = _get_wallet_text()

func _buy_shop_water() -> void:
	var price := _get_shop_water_price()
	if cash_balance < price:
		status_label.text = "SHOP  •  Need $%d, wallet has $%d" % [price, cash_balance]
		return
	cash_balance -= price
	water_bottles += 1
	_refresh_wallet()
	_save_game_settings()
	shop_purchase_button.text = "BUY WATER $%d" % price
	status_label.text = "PURCHASED WATER $%d  •  Bottles: %d  •  Cash: $%d" % [price, water_bottles, cash_balance]


func _drink_shop_water() -> void:
	if water_bottles <= 0:
		status_label.text = "INVENTORY  •  No water bottles"
		return
	water_bottles -= 1
	stamina = minf(100.0, stamina + 45.0)
	_refresh_wallet()
	stamina_label.text = "STAMINA  %d%%" % int(stamina)
	_save_game_settings()
	status_label.text = "DRANK WATER  •  Stamina restored"

func _buy_shop_snack() -> void:
	var price := maxi(1, int(ceil(35.0 * (1.0 - _get_reputation_discount_rate()))))
	if cash_balance < price:
		status_label.text = "SHOP  •  Need $%d, wallet has $%d" % [price, cash_balance]
		return
	cash_balance -= price
	snack_bars += 1
	_refresh_wallet()
	_save_game_settings()
	status_label.text = "SNACK PURCHASED  •  Inventory x%d  •  Cash $%d" % [snack_bars, cash_balance]


func _eat_shop_snack() -> void:
	if snack_bars <= 0:
		status_label.text = "INVENTORY  •  No snacks available"
		return
	snack_bars -= 1
	stamina = minf(100.0, stamina + 35.0)
	_refresh_wallet()
	stamina_label.text = "STAMINA  %d%%" % int(stamina)
	_save_game_settings()
	status_label.text = "SNACK EATEN  •  Stamina restored by 35"


func _toggle_shop_door() -> void:
	if not is_instance_valid(shop_door_pivot):
		return
	shop_door_open = not shop_door_open
	shop_door_pivot.rotation.y = -1.45 if shop_door_open else 0.0
	shop_interaction_button.text = "CLOSE SHOP" if shop_door_open else "OPEN SHOP"
	status_label.text = "SHOP OPEN  •  Walk inside" if shop_door_open else "SHOP CLOSED"


func _toggle_steering_mode() -> void:
	steering_mode = 1 - steering_mode
	var use_wheel := steering_mode == 1
	for button in steering_buttons:
		button.visible = not use_wheel
	steering_wheel.visible = use_wheel
	steering_mode_button.text = "STEER: WHEEL" if use_wheel else "STEER: BUTTONS"
	steer_input = 0.0
	steering_visual = 0.0
	status_label.text = "Steering mode: %s" % ("Virtual wheel" if use_wheel else "Left/right buttons")
	_save_game_settings()
	_update_settings_panel_labels()

func _set_wheel_steering(value: float) -> void:
	if steering_mode == 1:
		steer_input = value
		if not driving:
			_set_move(Vector2(value, move_dir.y))

func _style_drive_control(button: Button, accent: Color) -> void:
	# Rounded, translucent touch controls closer to modern open-world mobile driving HUDs.
	button.add_theme_font_size_override("font_size", 23 if button.custom_minimum_size.x >= 88.0 else 18)
	button.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.06, 0.10, 0.13))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.045, 0.065, 0.58)
	normal.border_color = Color(accent.r, accent.g, accent.b, 0.78)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(40)
	normal.content_margin_left = 5.0
	normal.content_margin_right = 5.0
	normal.content_margin_top = 5.0
	normal.content_margin_bottom = 5.0
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(accent.r, accent.g, accent.b, 0.88)
	pressed.border_color = Color(1.0, 1.0, 1.0, 0.95)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)

func _make_button(caption: String, button_width: float) -> Button:
	var button := MultiTouchButton.new()
	button.text = caption
	button.custom_minimum_size = Vector2(button_width, 48)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color(0.91, 0.96, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.34, 0.91, 1.0))
	button.add_theme_color_override("font_pressed_color", Color(0.025, 0.08, 0.12))
	button.add_theme_color_override("font_disabled_color", Color(0.48, 0.54, 0.60))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.065, 0.105, 0.86)
	normal.border_color = Color(0.16, 0.66, 0.82, 0.88)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 9.0
	normal.content_margin_right = 9.0
	normal.content_margin_top = 5.0
	normal.content_margin_bottom = 5.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.055, 0.17, 0.23, 0.94)
	hover.border_color = Color(0.32, 0.86, 1.0, 1.0)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.22, 0.72, 0.86, 0.96)
	pressed.border_color = Color(0.72, 0.95, 1.0, 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_stylebox_override("disabled", normal)
	return button

func _set_move(value: Vector2) -> void:
	move_dir = value.normalized()

func _refresh_button_steering() -> void:
	if steering_mode != 0:
		return
	steer_input = float(right_steer_held) - float(left_steer_held)
	_set_move(Vector2(steer_input, move_dir.y))

func _press_left() -> void:
	left_steer_held = true
	_refresh_button_steering()

func _release_left() -> void:
	left_steer_held = false
	_refresh_button_steering()

func _press_right() -> void:
	right_steer_held = true
	_refresh_button_steering()

func _release_right() -> void:
	right_steer_held = false
	_refresh_button_steering()

func _press_forward() -> void:
	throttle_input = 1.0
	_set_move(Vector2(move_dir.x, -1))

func _release_forward() -> void:
	throttle_input = 0.0
	_set_move(Vector2(move_dir.x, 0))

func _press_reverse() -> void:
	throttle_input = -1.0
	_set_move(Vector2(move_dir.x, 1))

func _release_reverse() -> void:
	throttle_input = 0.0
	_set_move(Vector2(move_dir.x, 0))

func _cycle_car_paint() -> void:
	if not driving and player.global_position.distance_to(car.global_position) > 5.5:
		status_label.text = "Move closer to the red car to use the paint shop"
		return
	paint_index = (paint_index + 1) % paint_colors.size()
	current_paint_color = paint_colors[paint_index]
	_refresh_car_paint()
	status_label.text = "GARAGE  •  Car color changed to %s" % paint_names[paint_index]
	_save_game_settings()

func _apply_custom_car_color(color: Color) -> void:
	if not driving and player.global_position.distance_to(car.global_position) > 5.5:
		status_label.text = "Move closer to your car to mix a custom paint color"
		return
	current_paint_color = color
	_refresh_car_paint()
	status_label.text = "GARAGE  •  Custom mixed paint applied"
	_save_game_settings()

func _apply_silver_paint() -> void:
	if not driving and player.global_position.distance_to(car.global_position) > 5.5:
		status_label.text = "Move closer to your car to use the silver finish"
		return
	current_paint_color = Color(0.72, 0.76, 0.80)
	finish_index = 2
	_refresh_car_paint()
	status_label.text = "GARAGE  •  Metallic silver finish applied"
	_save_game_settings()
func _refresh_car_paint() -> void:
	var metallic_values: Array[float] = [0.0, 0.25, 0.92]
	var roughness_values: Array[float] = [0.88, 0.22, 0.16]
	for body_mesh in [car_paint, suv_paint]:
		var material := _mat(current_paint_color)
		material.metallic = metallic_values[finish_index]
		material.roughness = roughness_values[finish_index]
		body_mesh.material_override = material
	_apply_imported_sedan_paint()
	_apply_imported_suv_paint()


func _apply_imported_suv_paint() -> void:
	if not is_instance_valid(suv_model):
		return
	var metallic_values: Array[float] = [0.0, 0.25, 0.92]
	var roughness_values: Array[float] = [0.88, 0.22, 0.16]
	for imported_part in suv_model.find_children("*", "MeshInstance3D", true, false):
		var imported_mesh := imported_part as MeshInstance3D
		if not String(imported_mesh.name).contains("Automotive_enamel") or imported_mesh.mesh == null:
			continue
		for surface_index in range(imported_mesh.mesh.get_surface_count()):
			var source_material := imported_mesh.mesh.surface_get_material(surface_index)
			if source_material is StandardMaterial3D:
				var body_material := source_material.duplicate() as StandardMaterial3D
				body_material.albedo_color = current_paint_color
				body_material.metallic = metallic_values[finish_index]
				body_material.roughness = roughness_values[finish_index]
				imported_mesh.set_surface_override_material(surface_index, body_material)


func _apply_imported_sedan_paint() -> void:
	if not is_instance_valid(sport_model):
		return
	var metallic_values: Array[float] = [0.0, 0.25, 0.92]
	var roughness_values: Array[float] = [0.88, 0.22, 0.16]
	for imported_part in sport_model.find_children("*", "MeshInstance3D", true, false):
		var imported_mesh := imported_part as MeshInstance3D
		var mesh_name := String(imported_mesh.name)
		if not (mesh_name in ["Body", "Sculpted body shell", "Hood center sculpt", "Roof", "Front splitter", "Rear diffuser", "Rear wing"] or mesh_name.begins_with("Side skirt")):
			continue
		# Preserve the GLB's authored base-color, normal and ORM textures. The
		# previous ShaderMaterial replaced imported surface materials and
		# flattened their texture detail into a red, grid-like looking body.
		imported_mesh.material_override = null
		if imported_mesh.mesh == null:
			continue
		for surface_index in range(imported_mesh.mesh.get_surface_count()):
			var source_material := imported_mesh.mesh.surface_get_material(surface_index)
			if source_material is StandardMaterial3D:
				var body_material := source_material.duplicate() as StandardMaterial3D
				body_material.albedo_color = current_paint_color
				body_material.metallic = metallic_values[finish_index]
				body_material.roughness = roughness_values[finish_index]
				imported_mesh.set_surface_override_material(surface_index, body_material)
			elif source_material == null:
				var body_material := StandardMaterial3D.new()
				body_material.albedo_color = current_paint_color
				body_material.metallic = metallic_values[finish_index]
				body_material.roughness = roughness_values[finish_index]
				imported_mesh.set_surface_override_material(surface_index, body_material)
			else:
				# Keep non-standard imported materials intact rather than
				# destroying their authored shader or texture setup.
				imported_mesh.set_surface_override_material(surface_index, null)


func _cycle_paint_finish() -> void:
	if not driving and player.global_position.distance_to(car.global_position) > 5.5:
		status_label.text = "Move closer to your car to change the paint finish"
		return
	finish_index = (finish_index + 1) % finish_names.size()
	_refresh_car_paint()
	status_label.text = "GARAGE  •  %s finish applied" % finish_names[finish_index]
	_save_game_settings()
func _cycle_rim_color() -> void:
	if not driving and player.global_position.distance_to(car.global_position) > 5.5:
		status_label.text = "Move closer to your car to customize the rims"
		return
	rim_index = (rim_index + 1) % rim_colors.size()
	for rim in sport_rims + suv_rims:
		var material := _mat(rim_colors[rim_index])
		material.metallic = 0.82
		material.roughness = 0.24
		rim.material_override = material
	status_label.text = "GARAGE  •  %s alloy rims fitted" % rim_names[rim_index]
	_save_game_settings()

func _toggle_spoiler() -> void:
	if selected_suv:
		status_label.text = "Spoiler customization is available on the Velocity Sport"
		return
	spoiler_enabled = not spoiler_enabled
	sport_spoiler.visible = spoiler_enabled
	status_label.text = "GARAGE  •  Rear spoiler %s" % ("installed" if spoiler_enabled else "removed")
	_save_game_settings()


func _upgrade_engine() -> void:
	if not driving and player.global_position.distance_to(car.global_position) > 6.5:
		status_label.text = "GARAGE  •  Move closer to your vehicle to tune the engine"
		return
	if engine_upgrade_level >= 3:
		status_label.text = "GARAGE  •  Engine is already at maximum stage"
		return
	var costs: Array[int] = [350, 600, 900]
	var cost := costs[engine_upgrade_level]
	if cash_balance < cost:
		status_label.text = "GARAGE  •  Engine upgrade needs $%d" % cost
		return
	cash_balance -= cost
	engine_upgrade_level += 1
	engine_upgrade_button.text = "ENGINE: STAGE %d" % engine_upgrade_level
	_refresh_wallet()
	_save_game_settings()
	status_label.text = "ENGINE TUNED  •  Stage %d installed  •  +8%% top speed" % engine_upgrade_level


func _upgrade_fuel_efficiency() -> void:
	if not driving and player.global_position.distance_to(car.global_position) > 6.5:
		status_label.text = "GARAGE  •  Move closer to your vehicle to tune fuel economy"
		return
	if fuel_efficiency_level >= 3:
		status_label.text = "GARAGE  •  Fuel economy is already at maximum stage"
		return
	var costs: Array[int] = [250, 450, 700]
	var cost := costs[fuel_efficiency_level]
	if cash_balance < cost:
		status_label.text = "GARAGE  •  Eco tune needs $%d" % cost
		return
	cash_balance -= cost
	fuel_efficiency_level += 1
	fuel_efficiency_button.text = "ECO TUNE: STAGE %d" % fuel_efficiency_level
	_refresh_wallet()
	_save_game_settings()
	status_label.text = "ECO TUNE INSTALLED  •  Fuel use reduced by %d%%" % (fuel_efficiency_level * 14)

func _cycle_vehicle_model() -> void:
	if driving:
		status_label.text = "Exit the vehicle before switching models"
		return
	if player.global_position.distance_to(car.global_position) > 6.5:
		status_label.text = "Move closer to the garage to switch vehicles"
		return
	if not bike_selected and selected_suv:
		bike_selected = true
		selected_suv = false
	elif bike_selected:
		bike_selected = false
		selected_suv = false
	else:
		selected_suv = true
	_apply_selected_vehicle_visual()
	status_label.text = "GARAGE  •  Selected %s" % ("STREET MOTORCYCLE" if bike_selected else ("CITY SUV" if selected_suv else "VELOCITY SPORT"))
	_save_game_settings()

func _update_control_visibility() -> void:
	for control in vehicle_buttons:
		control.visible = driving or transport_piloting
	for control in on_foot_buttons:
		control.visible = not driving and not transport_piloting
	if enter_exit_button:
		enter_exit_button.visible = driving or transport_piloting or (not vehicle_action_busy and player.global_position.distance_to(car.global_position) <= vehicle_interaction_range) or _has_nearby_transport()
		if transport_piloting:
			enter_exit_button.text = "EXIT " + transport_pilot_kind.to_upper()
		elif not driving:
			enter_exit_button.text = "RIDE" if bike_selected else "ENTER"
	if steering_mode_button:
		steering_mode_button.visible = driving
	if character_button:
		character_button.visible = not driving and active_property_interior_index < 0
	if camera_mode_button:
		camera_mode_button.visible = not driving
		camera_mode_button.text = "CAMERA: FIRST PERSON" if first_person_mode else "CAMERA: THIRD PERSON"
	if wardrobe_button:
		wardrobe_button.visible = not driving
	if steering_wheel:
		steering_wheel.visible = driving and steering_mode == 1
	for button in steering_buttons:
		button.visible = driving and steering_mode == 0

func _cycle_character_outfit() -> void:
	if driving or character_visuals.is_empty():
		return
	character_outfit_index[character_index] = (character_outfit_index[character_index] + 1) % 4
	var outfit_index := character_outfit_index[character_index]
	var jacket_sets := [
		[Color(0.035, 0.045, 0.06), Color(0.10, 0.20, 0.34), Color(0.16, 0.20, 0.12)],
		[Color(0.28, 0.12, 0.075), Color(0.12, 0.28, 0.20), Color(0.28, 0.24, 0.18)],
		[Color(0.12, 0.13, 0.16), Color(0.32, 0.16, 0.08), Color(0.18, 0.18, 0.22)],
		[Color(0.22, 0.22, 0.20), Color(0.10, 0.14, 0.22), Color(0.25, 0.20, 0.12)]
	]
	var pants_sets := [
		[Color(0.075, 0.08, 0.09), Color(0.055, 0.065, 0.08), Color(0.10, 0.105, 0.095)],
		[Color(0.16, 0.15, 0.13), Color(0.10, 0.13, 0.18), Color(0.12, 0.14, 0.11)],
		[Color(0.045, 0.055, 0.075), Color(0.07, 0.075, 0.08), Color(0.18, 0.16, 0.13)],
		[Color(0.22, 0.20, 0.17), Color(0.035, 0.045, 0.06), Color(0.08, 0.10, 0.09)]
	]
	var shirt_sets := [
		[Color(0.82, 0.83, 0.80), Color(0.88, 0.88, 0.84), Color(0.34, 0.35, 0.32)],
		[Color(0.78, 0.76, 0.69), Color(0.82, 0.84, 0.86), Color(0.78, 0.78, 0.72)],
		[Color(0.16, 0.17, 0.19), Color(0.22, 0.23, 0.25), Color(0.18, 0.18, 0.17)],
		[Color(0.90, 0.88, 0.82), Color(0.88, 0.88, 0.84), Color(0.80, 0.79, 0.73)]
	]
	var visual := character_visuals[character_index]
	for child in visual.get_children():
		if child is MeshInstance3D:
			var mesh_part := child as MeshInstance3D
			if not mesh_part.has_meta("outfit_category"):
				continue
			match String(mesh_part.get_meta("outfit_category")):
				"jacket": mesh_part.material_override = _mat(jacket_sets[outfit_index][character_index])
				"pants": mesh_part.material_override = _mat(pants_sets[outfit_index][character_index])
				"shirt": mesh_part.material_override = _mat(shirt_sets[outfit_index][character_index])
	var outfit_names := ["ORIGINAL", "CITY CASUAL", "STREET", "SMART"]
	wardrobe_button.text = "OUTFIT: " + outfit_names[outfit_index]
	status_label.text = "%s outfit changed  •  Wardrobe set %d/4" % [character_names[character_index], outfit_index + 1]


func _cycle_character() -> void:
	if driving:
		return
	var previous_index := character_index
	character_world_positions[previous_index] = player.global_position
	character_cash[previous_index] = cash_balance
	var next_index := (character_index + 1) % character_names.size()
	var next_position: Vector3 = character_world_positions[next_index]
	if is_instance_valid(protagonist_life_director):
		next_position = protagonist_life_director.call("switch_active_character", next_index, player.global_position)
	character_index = next_index
	character_cash[character_index] = maxi(0, character_cash[character_index])
	cash_balance = character_cash[character_index]
	_refresh_wallet()
	player.global_position = next_position
	character_world_positions[character_index] = next_position
	player.velocity = Vector3.ZERO
	camera_yaw = 0.0
	for index in range(character_visuals.size()):
		character_visuals[index].visible = index == character_index and not first_person_mode
	character_button.text = "CHAR: " + character_names[character_index]
	status_label.text = "Switched to %s  •  The other protagonists continue their daily lives" % character_names[character_index]
	mission_label.text = "FREE ROAM  •  %s's Dhaka" % character_names[character_index]
	_update_life_menu()
	if character_mission_active[character_index]:
		var active_mission: Dictionary = _get_personal_missions(character_index)[character_mission_steps[character_index]]
		var active_target: Vector3 = active_mission["target"]
		mission_label.text = "%s  •  %s" % [character_names[character_index], active_mission["detail"]]
		personal_mission_marker.global_position = Vector3(active_target.x, 0.18, active_target.z)
		personal_mission_marker.visible = true
	else:
		personal_mission_marker.visible = false
	_save_game_settings()

func _find_nearby_transport() -> Dictionary:
	if not is_instance_valid(transport_fleet_director):
		return {}
	var candidates: Array[Dictionary] = []
	for index in range(transport_fleet_director.boat_roots.size()):
		var boat: Node3D = transport_fleet_director.boat_roots[index]
		if is_instance_valid(boat):
			var kind: String = ["speedboat", "passenger_ferry", "fishing_boat"][index] if index < 3 else "speedboat"
			candidates.append({"kind": kind, "node": boat})
	var train_status: Dictionary = transport_fleet_director.call("get_train_status")
	if bool(train_status.get("doors_open", false)) and is_instance_valid(transport_fleet_director.train_root):
		candidates.append({"kind":"train","node":transport_fleet_director.train_root})
	for item in [
		{"kind": "aircraft", "node": transport_fleet_director.aircraft_root},
		{"kind": "helicopter", "node": transport_fleet_director.helicopter_root}
	]:
		if is_instance_valid(item["node"]):
			candidates.append(item)
	var best: Dictionary = {}
	var best_distance := 1.0e9
	for candidate in candidates:
		var target: Node3D = candidate["node"]
		var offset := target.global_position - player.global_position
		var horizontal_distance := Vector2(offset.x, offset.z).length()
		var kind_name := String(candidate["kind"])
		var is_aircraft := kind_name == "aircraft" or kind_name == "helicopter"
		var allowed := horizontal_distance <= (24.0 if is_aircraft else 14.0)
		if not is_aircraft:
			allowed = allowed and absf(offset.y) <= 5.5
		if allowed and horizontal_distance < best_distance:
			best_distance = horizontal_distance
			best = candidate
	return best


func _has_nearby_transport() -> bool:
	return not _find_nearby_transport().is_empty()


func _toggle_transport_control() -> bool:
	if driving:
		return false
	if not is_instance_valid(transport_fleet_director):
		return false
	if transport_piloting:
		var released: Dictionary = transport_fleet_director.call("end_control")
		if not bool(released.get("success", false)):
			status_label.text = "Transport control could not be released"
			return true
		if is_instance_valid(transport_pilot_node):
			player.global_position = transport_pilot_node.global_position + Vector3(2.2, 0.0, 1.8)
			if transport_pilot_kind == "aircraft" or transport_pilot_kind == "helicopter":
				player.global_position.y = 1.0
		player.visible = true
		player.velocity = Vector3.ZERO
		transport_piloting = false
		transport_pilot_kind = ""
		transport_pilot_node = null
		throttle_input = 0.0
		steer_input = 0.0
		move_dir = Vector2.ZERO
		status_label.text = "Exited transport • On foot"
		_update_control_visibility()
		return true
	var nearby := _find_nearby_transport()
	if nearby.is_empty():
		return false
	var kind := String(nearby["kind"])
	var target: Node3D = nearby["node"]
	var start_position := player.global_position + Vector3(0.0, 2.0, 0.0)
	var result: Dictionary = transport_fleet_director.call("board_train", player.global_position) if kind == "train" else transport_fleet_director.call("begin_control", kind, start_position)
	if not bool(result.get("success", false)):
		status_label.text = "Cannot board %s: %s" % [kind, String(result.get("reason", "unavailable"))]
		return true
	transport_piloting = true
	transport_pilot_kind = kind
	transport_pilot_node = target
	player.visible = false
	player.velocity = Vector3.ZERO
	throttle_input = 0.0
	steer_input = 0.0
	move_dir = Vector2.ZERO
	camera_yaw = 0.0
	status_label.text = "PILOTING %s • ▲ throttle • ◀ ▶ steer • NITRO/REV lift" % kind.to_upper()
	_update_control_visibility()
	return true


func _toggle_vehicle() -> void:
	if vehicle_action_busy:
		return
	var now_msec := Time.get_ticks_msec()
	if now_msec - last_vehicle_toggle_msec < 450:
		return
	last_vehicle_toggle_msec = now_msec
	if _toggle_transport_control():
		return

	if driving:
		vehicle_action_busy = true
		# Stop the car before the character opens the door and steps out.
		speed = 0.0
		throttle_input = 0.0
		steer_input = 0.0
		steering_visual = 0.0
		move_dir = Vector2.ZERO
		run_pressed = false
		jump_requested = false
		horn_pressed = false
		brake_pressed = false
		nitro_pressed = false
		drift_pressed = false
		if engine_audio and engine_audio.playing:
			engine_audio.stop()
		if horn_audio and horn_audio.playing:
			horn_audio.stop()
		var exit_offset := Vector3(-1.15 if bike_selected else -2.15, 0.0, 0.15).rotated(Vector3.UP, car.global_rotation.y)
		player.global_position = car.global_position + exit_offset
		player.global_position.y = car.global_position.y
		player.rotation.y = car.global_rotation.y
		player.visible = true
		var active_visual := character_visuals[character_index]
		active_visual.position = Vector3(0.0, -0.42, 0.0)
		active_visual.scale = Vector3(0.88, 0.88, 0.88)
		if not bike_selected and not vehicle_door_detached and not vehicle_door_open:
			_set_vehicle_door_open(true)
			var door_tween := create_tween()
			door_tween.tween_property(vehicle_door_pivot, "rotation:y", -1.08, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			await door_tween.finished
		var stand_tween := create_tween()
		stand_tween.set_parallel(true)
		stand_tween.tween_property(active_visual, "position", Vector3.ZERO, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		stand_tween.tween_property(active_visual, "scale", Vector3.ONE, 0.42)
		await stand_tween.finished
		if not bike_selected and not vehicle_door_jammed and not vehicle_door_detached:
			var close_tween := create_tween()
			close_tween.tween_property(vehicle_door_pivot, "rotation:y", 0.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			await close_tween.finished
			_set_vehicle_door_open(false)
		driving = false
		if enter_exit_button:
			enter_exit_button.text = "RIDE" if bike_selected else "ENTER"
		status_label.text = "On foot • Walk near your vehicle and tap ENTER"
	else:
		var distance_to_car := player.global_position.distance_to(car.global_position)
		if distance_to_car > vehicle_interaction_range:
			status_label.text = "Walk closer to your vehicle to enter"
			return
		vehicle_action_busy = true
		var side_offset := Vector3(-0.95 if bike_selected else -1.65, 0.0, -0.45).rotated(Vector3.UP, car.global_rotation.y)
		var door_approach := car.global_position + side_offset
		door_approach.y = player.global_position.y
		var approach_tween := create_tween()
		approach_tween.tween_property(player, "global_position", door_approach, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await approach_tween.finished
		player.rotation.y = car.global_rotation.y
		if not bike_selected and not vehicle_door_detached and not vehicle_door_open:
			_set_vehicle_door_open(true)
			var door_tween := create_tween()
			door_tween.tween_property(vehicle_door_pivot, "rotation:y", -1.08, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			await door_tween.finished
		var active_visual := character_visuals[character_index]
		var sit_tween := create_tween()
		sit_tween.set_parallel(true)
		sit_tween.tween_property(active_visual, "position", Vector3(0.0, -0.42, 0.0), 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		sit_tween.tween_property(active_visual, "scale", Vector3(0.88, 0.88, 0.88), 0.38)
		await sit_tween.finished
		player.visible = false
		if not bike_selected and not vehicle_door_jammed and not vehicle_door_detached:
			var close_tween := create_tween()
			close_tween.tween_property(vehicle_door_pivot, "rotation:y", 0.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			await close_tween.finished
			_set_vehicle_door_open(false)
		driving = true
		camera_yaw = 0.0
		if engine_audio and not engine_audio.playing:
			engine_audio.play()
		if enter_exit_button:
			enter_exit_button.text = "DISMOUNT" if bike_selected else "EXIT"
		status_label.text = "Riding motorcycle • Tap DISMOUNT to get off" if bike_selected else "Driving • Tap EXIT to open the door and get out"

	vehicle_action_busy = false
	_update_control_visibility()

func _advance_city_tour() -> void:
	mission_index += 1
	if mission_index >= mission_points.size():
		mission_complete = true
		cash_balance += 100
		_refresh_wallet()
		_save_game_settings()
		mission_label.text = "CITY TOUR COMPLETE  •  3/3 checkpoints reached"
		status_label.text = "CITY TOUR COMPLETE  •  $100 reward added to wallet!"
		checkpoint.visible = false
		return
	checkpoint.global_position = mission_points[mission_index]
	checkpoint_tag.text = mission_names[mission_index]
	mission_label.text = "CITY TOUR %02d/03  •  Reach %s" % [mission_index + 1, mission_names[mission_index]]
	status_label.text = "Checkpoint %d/3 reached! Next destination marked." % mission_index

func _input(event: InputEvent) -> void:
	# Keep camera gestures inside the unobstructed central area. The right side contains
	# Garage/Zoom controls and the lower band contains driving, ENTER, and character controls.
	var viewport_size := get_viewport().get_visible_rect().size
	var camera_area_right := viewport_size.x - 190.0
	var camera_area_bottom := viewport_size.y - 190.0

	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < camera_area_right and event.position.y < camera_area_bottom:
				camera_touch_positions[event.index] = event.position
				if camera_touch_positions.size() == 1:
					camera_dragging = true
					camera_touch_index = event.index
				elif camera_touch_positions.size() == 2:
					camera_dragging = false
					camera_pinch_distance = _get_camera_pinch_distance()
		else:
			camera_touch_positions.erase(event.index)
			if camera_touch_positions.size() >= 2:
				camera_pinch_distance = _get_camera_pinch_distance()
			elif camera_touch_positions.size() == 1:
				camera_touch_index = int(camera_touch_positions.keys()[0])
				camera_dragging = true
			else:
				camera_dragging = false
				camera_touch_index = -1
				camera_pinch_distance = 0.0
	elif event is InputEventScreenDrag:
		if camera_touch_positions.has(event.index):
			camera_touch_positions[event.index] = event.position
			if camera_touch_positions.size() >= 2:
				var new_distance := _get_camera_pinch_distance()
				if camera_pinch_distance > 0.0:
					camera_zoom = clampf(camera_zoom - (new_distance - camera_pinch_distance) * 0.0055, 0.25, 2.5)
				camera_pinch_distance = new_distance
			elif camera_dragging and event.index == camera_touch_index:
				_rotate_orbit_camera(event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			camera_dragging = event.position.x < camera_area_right and event.position.y < camera_area_bottom
		else:
			camera_dragging = false
	elif event is InputEventMouseMotion and camera_dragging:
		_rotate_orbit_camera(event.relative)

func _get_camera_pinch_distance() -> float:
	if camera_touch_positions.size() < 2:
		return 0.0
	var points: Array = camera_touch_positions.values()
	var first_point := Vector2(points[0])
	var second_point := Vector2(points[1])
	return first_point.distance_to(second_point)

func _rotate_orbit_camera(drag_delta: Vector2) -> void:
	camera_yaw -= drag_delta.x * camera_drag_sensitivity
	if first_person_mode and not driving:
		first_person_pitch = clampf(first_person_pitch - drag_delta.y * camera_drag_sensitivity, -0.85, 0.85)
	else:
		camera_pitch = clampf(camera_pitch + drag_delta.y * camera_drag_sensitivity, 0.15, 1.05)

func _toggle_camera_mode() -> void:
	if driving:
		if is_instance_valid(status_label):
			status_label.text = "CAMERA  •  Exit the vehicle to change on-foot view"
		return
	first_person_mode = not first_person_mode
	_save_game_settings()
	_update_settings_panel_labels()
	if first_person_mode:
		camera_yaw = player.global_rotation.y
		first_person_pitch = 0.0
	for index in range(character_visuals.size()):
		character_visuals[index].visible = index == character_index and not first_person_mode
	if is_instance_valid(camera_mode_button):
		camera_mode_button.text = "CAMERA: FIRST PERSON" if first_person_mode else "CAMERA: THIRD PERSON"
	status_label.text = "FIRST-PERSON VIEW" if first_person_mode else "THIRD-PERSON VIEW"

func _zoom_in() -> void:
	camera_zoom = clampf(camera_zoom - 0.18, 0.25, 2.5)

func _zoom_out() -> void:
	camera_zoom = clampf(camera_zoom + 0.18, 0.25, 2.5)

func _process(delta: float) -> void:
	var cinematic_director := get_node_or_null("Cinematic_Mission_Director")
	if cinematic_director != null:
		cinematic_director.call("tick", delta)
	if speed_camera_flash_timer > 0.0:
		speed_camera_flash_timer = maxf(0.0, speed_camera_flash_timer - delta)
		if speed_camera_flash_timer <= 0.0 and active_speed_camera_flash >= 0 and active_speed_camera_flash < speed_camera_flash_lights.size():
			speed_camera_flash_lights[active_speed_camera_flash].visible = false
			active_speed_camera_flash = -1
	_update_character_idle_poses(delta)
	_update_character_animation_state(delta)
	if is_instance_valid(wildlife_director):
		wildlife_director.call("set_follow_target", car if driving and is_instance_valid(car) else player)
	_update_imported_sedan_wheels(delta)
	time_of_day = fposmod(time_of_day + delta / 2880.0, 1.0)
	day_night_visual_refresh += delta
	if day_night_visual_refresh >= 0.25:
		day_night_visual_refresh = 0.0
		_update_day_night_visuals()
	if night_lighting_state == 1:
		city_light_culling_refresh += delta
		if city_light_culling_refresh >= 0.5:
			city_light_culling_refresh = 0.0
			_refresh_nearby_city_lights()
	world_clock_refresh += delta
	if world_clock_refresh >= 1.0:
		world_clock_refresh = 0.0
		_update_world_clock()
	world_time_save_refresh += delta
	if world_time_save_refresh >= 30.0:
		world_time_save_refresh = 0.0
		_save_game_settings()
	_update_side_job(delta)
	interaction_proximity_refresh += delta
	if interaction_proximity_refresh >= 0.15:
		interaction_proximity_refresh = 0.0
		_refresh_interaction_proximity()
	character_autosave_timer += delta
	if character_autosave_timer >= 15.0 and is_instance_valid(player):
		character_autosave_timer = 0.0
		if active_property_interior_index < 0:
			character_world_positions[character_index] = player.global_position
			_save_game_settings()
func _check_speed_cameras() -> void:
	if not driving or not is_instance_valid(car):
		return
	var speed_kmh := absf(speed) * 3.6
	for index in range(speed_camera_positions.size()):
		var distance := car.global_position.distance_to(speed_camera_positions[index])
		var violation: Dictionary = traffic_law_system.check_speed_camera(speed_kmh, distance)
		if violation.is_empty():
			continue
		var fine := int(violation["fine"])
		cash_balance = maxi(0, cash_balance - fine)
		_refresh_wallet()
		status_label.text = "SPEED CAMERA  •  %d km/h in %d zone  •  -$%d" % [int(violation["speed_kmh"]), int(violation["speed_limit_kmh"]), fine]
		if index < speed_camera_flash_lights.size():
			for flash in speed_camera_flash_lights:
				flash.visible = false
			speed_camera_flash_lights[index].visible = true
			active_speed_camera_flash = index
			speed_camera_flash_timer = 0.35
		_save_game_settings()
		break


func _refresh_interaction_proximity() -> void:
	if is_instance_valid(enter_exit_button):
		var car_distance_for_prompt := player.global_position.distance_to(car.global_position)
		enter_exit_button.visible = driving or (not vehicle_action_busy and car_distance_for_prompt <= vehicle_interaction_range)
		enter_exit_button.text = "EXIT" if driving else "ENTER VEHICLE"
	if not driving and is_instance_valid(shop_door_pivot) and is_instance_valid(shop_interaction_button):
		var shop_distance := player.global_position.distance_to(shop_entrance_position)
		shop_interaction_button.visible = shop_distance < 4.8
		shop_interaction_button.text = "OPEN SHOP" if not shop_door_open else "CLOSE SHOP"
		var counter_distance := player.global_position.distance_to(shop_counter_position)
		shop_purchase_button.visible = shop_door_open and counter_distance < 3.0
		shop_snack_button.visible = shop_door_open and counter_distance < 3.0
	else:
		if is_instance_valid(shop_interaction_button):
			shop_interaction_button.visible = false
		if is_instance_valid(shop_purchase_button):
			shop_purchase_button.visible = false
		if is_instance_valid(shop_snack_button):
			shop_snack_button.visible = false
	if is_instance_valid(shop_purchase_button):
		shop_purchase_button.text = "BUY WATER $%d" % _get_shop_water_price()
	if is_instance_valid(shop_drink_button):
		shop_drink_button.visible = not driving and water_bottles > 0
	if is_instance_valid(shop_snack_button):
		shop_snack_button.text = "BUY SNACK $%d" % maxi(1, int(ceil(35.0 * (1.0 - _get_reputation_discount_rate()))))
	if is_instance_valid(snack_eat_button):
		snack_eat_button.visible = not driving and snack_bars > 0
	if is_instance_valid(service_button):
		var near_service := false
		if driving and absf(speed) < 1.5:
			for station_position in service_station_positions:
				if car.global_position.distance_to(station_position) < 9.0:
					near_service = true
					break
		service_button.visible = near_service
		service_button.text = "SERVICE  •  $%d" % _get_service_cost()
		fuel_grade_button.visible = near_service
		fuel_grade_button.text = "FUEL: " + vehicle_fuel_model.get_grade_name(fuel_grade_index)
		refuel_button.visible = near_service and fuel_level < 99.9
		refuel_button.text = "REFUEL  •  $%d" % vehicle_fuel_model.get_refuel_quote(fuel_level, fuel_grade_index, _get_reputation_discount_rate())
	if is_instance_valid(home_rest_button):
		home_rest_button.visible = not driving and player.global_position.distance_to(character_home_positions[character_index]) < 9.0
	_update_property_proximity()
	_update_institution_proximity()
	_update_bank_proximity()
	_update_race_proximity()
	_update_collectible_proximity()
	_update_business_proximity()
	_update_facility_proximity()
	nearest_random_encounter = not driving and is_instance_valid(random_encounter_director) and bool(random_encounter_director.call("can_interact", 5.0))
	nearest_pedestrian_index = -1
	var nearest_pedestrian_distance := 4.2
	if not driving:
		for i in range(pedestrians.size()):
			var pedestrian_body := pedestrians[i]["body"] as CharacterBody3D
			var distance_to_pedestrian := player.global_position.distance_to(pedestrian_body.global_position)
			if distance_to_pedestrian < nearest_pedestrian_distance:
				nearest_pedestrian_distance = distance_to_pedestrian
				nearest_pedestrian_index = i
	if is_instance_valid(npc_talk_button):
		npc_talk_button.visible = (nearest_random_encounter or nearest_pedestrian_index >= 0) and not driving
		if nearest_random_encounter:
			npc_talk_button.text = "HELP MOTORIST"
		elif nearest_pedestrian_index >= 0:
			npc_talk_button.text = "TALK • " + String(pedestrians[nearest_pedestrian_index]["name"])
	_update_personal_life()

func _update_property_proximity() -> void:
	nearest_property_index = -1
	if driving or not is_instance_valid(player):
		property_action_button.visible = false
		property_upgrade_button.visible = false
		return
	var nearest_distance := 10.0
	for index in range(property_nodes.size()):
		var distance := player.global_position.distance_to(property_nodes[index].global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_property_index = index
	property_action_button.visible = nearest_property_index >= 0
	property_upgrade_button.visible = nearest_property_index >= 0 and bool(property_portfolio.get_property_info(nearest_property_index).get("owned", false)) and int(property_portfolio.get_property_info(nearest_property_index).get("upgrade_level", 0)) < 3
	if nearest_property_index >= 0:
		var info: Dictionary = property_portfolio.get_property_info(nearest_property_index)
		if bool(info.get("owned", false)):
			var pending := int(info.get("pending", 0))
			property_action_button.text = "COLLECT RENT  •  $%d" % pending if pending > 0 else "ENTER PROPERTY"
			property_upgrade_button.text = "UPGRADE  •  $%d" % int(info.get("upgrade_cost", 0))
		else:
			property_action_button.text = "BUY  •  $%d" % int(info.get("price", 0))


func _interact_with_property() -> void:
	if driving or nearest_property_index < 0:
		return
	var info: Dictionary = property_portfolio.get_property_info(nearest_property_index)
	if bool(info.get("owned", false)):
		var pending := int(info.get("pending", 0))
		if pending > 0:
			var collected := property_portfolio.collect_rent(nearest_property_index)
			cash_balance += collected
			_refresh_wallet()
			status_label.text = "PROPERTY INCOME  •  %s  •  +$%d" % [String(info.get("name", "PROPERTY")), collected]
		else:
			_enter_property_interior(nearest_property_index)
	else:
		var result: Dictionary = property_portfolio.purchase(nearest_property_index, cash_balance)
		if bool(result.get("success", false)):
			cash_balance = int(result["cash_after"])
			_refresh_wallet()
			status_label.text = "PROPERTY PURCHASED  •  %s" % String(info.get("name", "PROPERTY"))
		else:
			status_label.text = "PROPERTY  •  Need $%d more" % int(result.get("shortfall", 0))
	_update_property_proximity()
	_save_game_settings()


func _enter_property_interior(index: int) -> void:
	if index < 0 or index >= property_interior_nodes.size() or not is_instance_valid(player):
		return
	property_return_position = player.global_position
	character_world_positions[character_index] = property_return_position
	active_property_interior_index = index
	active_property_floor = 1
	player.global_position = property_interior_nodes[index].global_position + Vector3(0.0,1.0,5.2)
	player.velocity = Vector3.ZERO
	property_exit_button.visible = true
	property_floor_up_button.visible = true
	property_floor_down_button.visible = true
	_update_property_floor_buttons()
	status_label.text = "PROPERTY INTERIOR  •  %s  •  Explore, then exit when ready" % String(property_portfolio.get_property_info(index).get("name","PROPERTY"))
	_update_control_visibility()
	_save_game_settings()


func _move_property_floor_up() -> void:
	if active_property_interior_index < 0 or active_property_floor >= 3 or not is_instance_valid(player):
		return
	active_property_floor += 1
	_teleport_to_property_floor()


func _move_property_floor_down() -> void:
	if active_property_interior_index < 0 or active_property_floor <= 1 or not is_instance_valid(player):
		return
	active_property_floor -= 1
	_teleport_to_property_floor()


func _teleport_to_property_floor() -> void:
	var interior := property_interior_nodes[active_property_interior_index]
	player.global_position = interior.global_position + Vector3(-6.5, 1.0 + float(active_property_floor - 1) * 4.5, 5.2)
	player.velocity = Vector3.ZERO
	_update_property_floor_buttons()
	status_label.text = "PROPERTY INTERIOR  •  FLOOR %d / 3" % active_property_floor


func _update_property_floor_buttons() -> void:
	if is_instance_valid(property_floor_up_button):
		property_floor_up_button.disabled = active_property_floor >= 3
		property_floor_up_button.text = "ELEVATOR  •  UP  [%d/3]" % active_property_floor
	if is_instance_valid(property_floor_down_button):
		property_floor_down_button.disabled = active_property_floor <= 1
		property_floor_down_button.text = "ELEVATOR  •  DOWN  [%d/3]" % active_property_floor


func get_property_interior_audit() -> Dictionary:
	var floor_counts: Array[int] = []
	var elevator_counts: Array[int] = []
	for interior in property_interior_nodes:
		var floors := 0
		var elevators := 0
		for child in interior.get_children():
			if String(child.name).begins_with("Floor_"):
				floors += 1
				for floor_child in child.get_children():
					if String(floor_child.name).begins_with("Elevator_Core_Floor_"):
						elevators += 1
		floor_counts.append(floors)
		elevator_counts.append(elevators)
	return {"interior_count":property_interior_nodes.size(),"floor_counts":floor_counts,"elevator_counts":elevator_counts,"active_floor":active_property_floor,"active_interior":active_property_interior_index}


func _exit_property_interior() -> void:
	if active_property_interior_index < 0 or not is_instance_valid(player):
		return
	player.global_position = property_return_position
	player.velocity = Vector3.ZERO
	character_world_positions[character_index] = player.global_position
	active_property_interior_index = -1
	active_property_floor = 1
	property_exit_button.visible = false
	property_floor_up_button.visible = false
	property_floor_down_button.visible = false
	status_label.text = "PROPERTY EXITED  •  Back in Dhaka"
	_update_control_visibility()
	_save_game_settings()


func _upgrade_nearest_property() -> void:
	if driving or nearest_property_index < 0:
		return
	var result: Dictionary = property_portfolio.upgrade(nearest_property_index, cash_balance)
	if bool(result.get("success", false)):
		cash_balance = int(result["cash_after"])
		_apply_property_upgrade_visual(nearest_property_index)
		_refresh_wallet()
		status_label.text = "PROPERTY UPGRADED  •  LEVEL %d  •  RENT +35%%" % int(result["level"])
	else:
		status_label.text = "PROPERTY UPGRADE  •  %s" % String(result.get("reason", "unavailable")).to_upper()
	_update_property_proximity()
	_save_game_settings()


func _update_institution_proximity() -> void:
	nearest_institution_index = -1
	if driving or not is_instance_valid(player):
		institution_action_button.visible = false
		return
	var nearest_distance := 12.0
	for index in range(institution_nodes.size()):
		var distance := player.global_position.distance_to(institution_nodes[index].global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_institution_index = index
	var wanted := int(police_pursuit_system.get("wanted_level")) if is_instance_valid(police_pursuit_system) else 0
	institution_action_button.visible = nearest_institution_index == 0 and stamina < 99.5 or nearest_institution_index == 1 and wanted > 0
	if nearest_institution_index == 0:
		institution_action_button.text = "HOSPITAL TREATMENT  •  $%d" % city_institution_service.HOSPITAL_TREATMENT_COST
	elif nearest_institution_index == 1:
		institution_action_button.text = "PAY BAIL  •  $%d" % (city_institution_service.BAIL_PER_WANTED_LEVEL * wanted)


func _interact_with_city_institution() -> void:
	if driving or nearest_institution_index < 0:
		return
	if nearest_institution_index == 0:
		var treatment: Dictionary = city_institution_service.treat(cash_balance, stamina)
		if bool(treatment.get("success", false)):
			cash_balance = int(treatment["cash_after"])
			stamina = float(treatment["stamina_after"])
			_refresh_wallet()
			status_label.text = "HOSPITAL  •  Treatment complete  •  Stamina restored"
		else:
			status_label.text = "HOSPITAL  •  %s" % String(treatment.get("reason", "unavailable")).to_upper()
	elif nearest_institution_index == 1:
		var wanted := int(police_pursuit_system.get("wanted_level")) if is_instance_valid(police_pursuit_system) else 0
		var bail: Dictionary = city_institution_service.pay_bail(cash_balance, wanted)
		if bool(bail.get("success", false)):
			cash_balance = int(bail["cash_after"])
			police_pursuit_system.call("clear_wanted")
			_refresh_wallet()
			status_label.text = "POLICE HQ  •  Bail paid  •  Wanted level cleared"
		else:
			status_label.text = "POLICE HQ  •  %s" % String(bail.get("reason", "unavailable")).to_upper()
	_update_institution_proximity()
	_save_game_settings()


func _update_bank_proximity() -> void:
	var near_bank := not driving and is_instance_valid(player) and is_instance_valid(bank_node) and player.global_position.distance_to(bank_node.global_position) < 11.0
	bank_deposit_button.visible = near_bank and cash_balance > 0
	bank_withdraw_button.visible = near_bank and bank_balance > 0
	if near_bank:
		bank_deposit_button.text = "DEPOSIT ALL  •  $%d" % cash_balance
		var withdraw_amount := mini(500, bank_balance)
		bank_withdraw_button.text = "WITHDRAW  •  $%d  /  BAL $%d" % [withdraw_amount, bank_balance]


func _bank_deposit_all() -> void:
	var result: Dictionary = banking_system.deposit(cash_balance, bank_balance, cash_balance)
	if bool(result.get("success", false)):
		cash_balance = int(result["cash_after"])
		bank_balance = int(result["balance_after"])
		_refresh_wallet()
		status_label.text = "BANK DEPOSIT  •  $%d transferred to account" % int(result["amount"])
	else:
		status_label.text = "BANK  •  %s" % String(result.get("reason", "unavailable")).to_upper()
	_update_bank_proximity()
	_save_game_settings()


func _bank_withdraw() -> void:
	var amount := mini(500, bank_balance)
	var result: Dictionary = banking_system.withdraw(cash_balance, bank_balance, amount)
	if bool(result.get("success", false)):
		cash_balance = int(result["cash_after"])
		bank_balance = int(result["balance_after"])
		_refresh_wallet()
		status_label.text = "BANK WITHDRAWAL  •  $%d added to wallet" % int(result["amount"])
	else:
		status_label.text = "BANK  •  %s" % String(result.get("reason", "unavailable")).to_upper()
	_update_bank_proximity()
	_save_game_settings()


func _update_race_proximity() -> void:
	var active_index := int(race_system.active_race)
	if active_index >= 0:
		race_start_button.visible = false
		race_hud_label.visible = true
		var info: Dictionary = race_system.get_race_info(active_index)
		race_hud_label.text = "%s  •  CHECKPOINT %d/%d  •  %ds" % [String(info["name"]), int(race_system.checkpoint_index), int(info["checkpoint_count"]), int(ceil(race_system.elapsed_time))]
		return
	race_hud_label.visible = false
	nearest_race_index = -1
	if not driving or not is_instance_valid(car):
		race_start_button.visible = false
		return
	var nearest_distance := 14.0
	for index in range(race_start_positions.size()):
		var distance := car.global_position.distance_to(race_start_positions[index])
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_race_index = index
	race_start_button.visible = nearest_race_index >= 0
	if nearest_race_index >= 0:
		var info: Dictionary = race_system.get_race_info(nearest_race_index)
		race_start_button.text = "START %s  •  $%d" % [String(info["name"]), int(info["reward"])]


func _start_nearest_race() -> void:
	if not driving or nearest_race_index < 0:
		return
	if not race_system.start(nearest_race_index):
		return
	_set_race_markers(nearest_race_index)
	status_label.text = "RACE STARTED  •  Hit every glowing checkpoint"
	_update_race_proximity()
	_save_game_settings()


func _set_race_markers(race_index: int) -> void:
	for index in range(race_markers_by_race.size()):
		var markers: Array = race_markers_by_race[index]
		for marker_index in range(markers.size()):
			var marker := markers[marker_index] as MeshInstance3D
			marker.visible = index == race_index and marker_index == int(race_system.checkpoint_index)


func _update_active_race(delta: float) -> void:
	if int(race_system.active_race) < 0:
		return
	if not driving or not is_instance_valid(car):
		race_system.cancel()
		for markers in race_markers_by_race:
			for marker in markers:
				(marker as MeshInstance3D).visible = false
		status_label.text = "RACE CANCELLED  •  Vehicle exited"
		_update_race_proximity()
		return
	race_system.advance_time(delta)
	var target: Vector3 = race_system.get_current_checkpoint()
	if car.global_position.distance_to(target) > 8.0:
		return
	var result: Dictionary = race_system.advance_checkpoint()
	if bool(result.get("completed", false)):
		for markers in race_markers_by_race:
			for marker in markers:
				(marker as MeshInstance3D).visible = false
		var reward := int(result.get("reward", 0))
		cash_balance += reward
		_refresh_wallet()
		var record_text := "  •  NEW BEST TIME" if bool(result.get("new_record", false)) else ""
		status_label.text = "RACE COMPLETE  •  %s  •  %ds  •  +$%d%s" % [String(result.get("name", "RACE")), int(float(result.get("time", 0.0))), reward, record_text]
		_save_game_settings()
	else:
		_set_race_markers(int(race_system.active_race))
		status_label.text = "RACE CHECKPOINT  •  %d/%d" % [int(result.get("checkpoint_index", 0)), int(result.get("checkpoint_count", 0))]
	_update_race_proximity()


func _update_collectible_proximity() -> void:
	nearest_collectible_index = -1
	if driving or not is_instance_valid(player):
		collectible_action_button.visible = false
		return
	var nearest_distance := 4.5
	for index in range(collectible_nodes.size()):
		if collectible_system.is_collected(index):
			continue
		var distance := player.global_position.distance_to(collectible_nodes[index].global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_collectible_index = index
	collectible_action_button.visible = nearest_collectible_index >= 0
	if nearest_collectible_index >= 0:
		collectible_action_button.text = "COLLECT TOKEN  •  %d/%d" % [collectible_system.get_collected_count(), collectible_system.get_count()]


func _collect_nearest_token() -> void:
	if driving or nearest_collectible_index < 0:
		return
	var result: Dictionary = collectible_system.collect(nearest_collectible_index)
	if not bool(result.get("success", false)):
		return
	collectible_nodes[nearest_collectible_index].visible = false
	cash_balance += int(result.get("reward", 0))
	_refresh_wallet()
	status_label.text = "HERITAGE TOKEN FOUND  •  +$%d  •  %d/%d" % [int(result.get("reward", 0)), int(result.get("collected_count", 0)), int(result.get("total", 0))]
	if bool(result.get("all_collected", false)):
		status_label.text = "DHAKA HERITAGE SET COMPLETE  •  BONUS +$500"
		cash_balance += 500
		_refresh_wallet()
	_update_collectible_proximity()
	_save_game_settings()


func _update_business_proximity() -> void:
	nearest_business_index = -1
	if driving or not is_instance_valid(player):
		business_action_button.visible = false
		business_upgrade_button.visible = false
		return
	var nearest_distance := 11.0
	for index in range(business_nodes.size()):
		var distance := player.global_position.distance_to(business_nodes[index].global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_business_index = index
	business_action_button.visible = nearest_business_index >= 0
	business_upgrade_button.visible = nearest_business_index >= 0 and bool(business_portfolio.get_business_info(nearest_business_index).get("owned", false)) and int(business_portfolio.get_business_info(nearest_business_index).get("upgrade_level", 0)) < 3
	if nearest_business_index >= 0:
		var info: Dictionary = business_portfolio.get_business_info(nearest_business_index)
		if bool(info.get("owned", false)):
			business_action_button.text = "COLLECT INCOME  •  $%d" % int(info.get("pending", 0))
			business_upgrade_button.text = "UPGRADE  •  $%d" % int(info.get("upgrade_cost", 0))
		else:
			business_action_button.text = "BUY BUSINESS  •  $%d" % int(info.get("price", 0))


func _interact_with_business() -> void:
	if driving or nearest_business_index < 0:
		return
	var info: Dictionary = business_portfolio.get_business_info(nearest_business_index)
	if bool(info.get("owned", false)):
		var collected := business_portfolio.collect_income(nearest_business_index)
		if collected > 0:
			cash_balance += collected
			_refresh_wallet()
			status_label.text = "BUSINESS INCOME  •  %s  •  +$%d" % [String(info.get("name", "BUSINESS")), collected]
		else:
			status_label.text = "BUSINESS  •  Income builds while you play"
	else:
		var result: Dictionary = business_portfolio.purchase(nearest_business_index, cash_balance)
		if bool(result.get("success", false)):
			cash_balance = int(result["cash_after"])
			_refresh_wallet()
			status_label.text = "BUSINESS ACQUIRED  •  %s" % String(info.get("name", "BUSINESS"))
		else:
			status_label.text = "BUSINESS  •  Need $%d more" % int(result.get("shortfall", 0))
	_update_business_proximity()
	_save_game_settings()


func _upgrade_nearest_business() -> void:
	if driving or nearest_business_index < 0:
		return
	var result: Dictionary = business_portfolio.upgrade(nearest_business_index, cash_balance)
	if bool(result.get("success", false)):
		cash_balance = int(result["cash_after"])
		_refresh_wallet()
		status_label.text = "BUSINESS UPGRADED  •  LEVEL %d  •  INCOME +30%%" % int(result["level"])
	else:
		status_label.text = "BUSINESS UPGRADE  •  %s" % String(result.get("reason", "unavailable")).to_upper()
	_update_business_proximity()
	_save_game_settings()


func _update_facility_proximity() -> void:
	nearest_facility_index = -1
	if driving or not is_instance_valid(player):
		facility_action_button.visible = false
		return
	var nearest_distance := 12.0
	for index in range(facility_nodes.size()):
		var distance := player.global_position.distance_to(facility_nodes[index].global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_facility_index = index
	facility_action_button.visible = nearest_facility_index >= 0
	if nearest_facility_index == 0:
		facility_action_button.text = "HOTEL CHECK-IN  •  $120"
	elif nearest_facility_index == 1:
		var costs: Array[int] = [600,1200,2000]
		facility_action_button.visible = driving_skill_level < 3
		facility_action_button.text = "DRIVING LESSON  •  $%d" % costs[driving_skill_level] if driving_skill_level < 3 else "DRIVING SKILL MAXED"


func _interact_with_city_facility() -> void:
	if driving or nearest_facility_index < 0:
		return
	if nearest_facility_index == 0:
		var result: Dictionary = city_facility_service.hotel_check_in(cash_balance,stamina)
		if bool(result.get("success",false)):
			cash_balance = int(result["cash_after"])
			stamina = float(result["stamina_after"])
			time_of_day = 0.34
			_update_day_night_visuals()
			_refresh_wallet()
			status_label.text = "HOTEL CHECK-IN  •  Rested and ready for a new day"
		else:
			status_label.text = "HOTEL  •  %s" % String(result.get("reason","unavailable")).to_upper()
	elif nearest_facility_index == 1:
		var result: Dictionary = city_facility_service.train_driving(cash_balance,driving_skill_level)
		if bool(result.get("success",false)):
			cash_balance = int(result["cash_after"])
			driving_skill_level = int(result["level"])
			_refresh_wallet()
			status_label.text = "DRIVING ACADEMY  •  Skill level %d unlocked" % driving_skill_level
		else:
			status_label.text = "DRIVING ACADEMY  •  %s" % String(result.get("reason","unavailable")).to_upper()
	_update_facility_proximity()
	_save_game_settings()


func _talk_to_nearest_pedestrian() -> void:
	if driving:
		return
	if nearest_random_encounter and is_instance_valid(random_encounter_director):
		var encounter_result: Dictionary = random_encounter_director.call("interact", "help")
		cash_balance += int(encounter_result.get("reward", 0))
		_refresh_wallet()
		status_label.text = String(encounter_result.get("message", "Roadside encounter resolved."))
		nearest_random_encounter = false
		_refresh_interaction_proximity()
		_save_game_settings()
		return
	if nearest_pedestrian_index < 0 or nearest_pedestrian_index >= pedestrians.size():
		return
	var npc_index := nearest_pedestrian_index
	var pedestrian: Dictionary = pedestrians[npc_index]
	var lines: Array = pedestrian["dialogue"]
	if lines.is_empty():
		return
	var dialogue_index := pedestrian_dialogue_counts[npc_index] % lines.size()
	var spoken_line := String(lines[dialogue_index])
	if String(pedestrian.get("last_player_event", "")) == "horn":
		spoken_line = "Please be careful with the horn! You startled me earlier."
		pedestrian["last_player_event"] = ""
	var message := "%s  •  \"%s\"" % [String(pedestrian["name"]).to_upper(), spoken_line]
	pedestrian_dialogue_counts[npc_index] += 1
	pedestrian_relationships[npc_index] = mini(100, pedestrian_relationships[npc_index] + 5)
	pedestrian["relationship"] = pedestrian_relationships[npc_index]
	var personality_line := "Friendly neighbour" if String(pedestrian["personality"]) in ["friendly", "helpful"] else "Local resident"
	message += "  •  %s | TRUST %d/100" % [personality_line, pedestrian_relationships[npc_index]]
	if not pedestrian_met[npc_index]:
		pedestrian_met[npc_index] = true
		city_reputation = mini(6, city_reputation + 1)
		cash_balance += 25
		message += "  •  FIRST MEETING +$25"
		if city_reputation == 1:
			message += "  •  LOCAL SHOP & SERVICE DISCOUNTS UNLOCKED"
		if city_reputation == 3:
			cash_balance += 75
			message += "  •  NEIGHBOURHOOD TRUST BONUS +$75"
		elif city_reputation == 6:
			cash_balance += 150
			message += "  •  CITYWIDE TRUST BONUS +$150"
	_refresh_wallet()
	status_label.text = message
	_save_game_settings()

func _get_traffic_following_speed(vehicle_index: int, base_speed: float, direction: float, traffic_list: Array = []) -> float:
	var active_traffic: Array = traffic_list if not traffic_list.is_empty() else traffic_cars
	if vehicle_index < 0 or vehicle_index >= active_traffic.size():
		return base_speed
	var vehicle: Node3D = active_traffic[vehicle_index] as Node3D
	var lane_id := int(vehicle.get_meta("traffic_lane_id", vehicle_index % 2))
	for other_index in range(active_traffic.size()):
		if other_index == vehicle_index:
			continue
		var other: Node3D = active_traffic[other_index] as Node3D
		var other_lane_id := int(other.get_meta("traffic_lane_id", other_index % 2))
		if other_lane_id != lane_id:
			continue
		if absf(other.position.x - vehicle.position.x) > 2.6:
			continue
		var gap := (other.position.z - vehicle.position.z) * direction
		if gap < 0.0:
			gap += 96.0
		if gap > 0.0 and gap < 13.0:
			var safe_follow_speed := maxf(0.0, (gap - 3.0) * 0.5)
			base_speed = minf(base_speed, safe_follow_speed)
	return base_speed


func _move_traffic(delta: float) -> void:
	var traffic_pace := 0.78 if time_of_day < 0.22 or time_of_day >= 0.78 else 1.0
	# Morning and evening rush periods move city traffic more quickly.
	if (time_of_day >= 0.28 and time_of_day <= 0.38) or (time_of_day >= 0.66 and time_of_day <= 0.76):
		traffic_pace = 1.18
	for i in range(traffic_cars.size()):
		var traffic := traffic_cars[i]
		var direction := 1.0 if i % 2 == 0 else -1.0
		var approaching_signal := (i % 2 == 0 and traffic.position.z >= -13.0 and traffic.position.z <= -5.0) or (i % 2 == 1 and traffic.position.z >= 5.0 and traffic.position.z <= 13.0)
		var green_for_lane := traffic_light_phase == 0 if i % 2 == 0 else traffic_light_phase == 2
		# The protected pedestrian phase is an all-red clearance for every vehicle in the junction.
		var should_stop := traffic_light_phase == 4 or (approaching_signal and not green_for_lane)
		# Give dispatched ambulances a clear corridor: nearby traffic brakes while an
		# emergency unit is travelling through the street, then resumes normally.
		if is_instance_valid(emergency_response_system):
			var active_emergency_units: Array = emergency_response_system.get("active_units")
			for emergency_unit in active_emergency_units:
				var emergency_vehicle := emergency_unit.get("vehicle") as Node3D
				var emergency_phase := String(emergency_unit.get("phase", ""))
				if not is_instance_valid(emergency_vehicle) or not emergency_phase in ["enroute", "returning"]:
					continue
				var traffic_xz := Vector2(traffic.global_position.x, traffic.global_position.z)
				var emergency_xz := Vector2(emergency_vehicle.global_position.x, emergency_vehicle.global_position.z)
				if traffic_xz.distance_to(emergency_xz) < 10.5:
					should_stop = true
					break
		# Brake lamps only need a material update when this vehicle changes stop state.
		# Avoid rewriting the same material values on every physics tick.
		var was_stopped := bool(traffic.get_meta("traffic_stopped", false))
		if was_stopped != should_stop:
			traffic.set_meta("traffic_stopped", should_stop)
			for brake_lamp in traffic_brake_lamps[i]:
				var brake_material := brake_lamp.material_override as StandardMaterial3D
				if brake_material:
					brake_material.emission_energy_multiplier = 1.0 if should_stop else 0.18
		var desired_speed := (5.0 + float(i % 2) * 1.5) * traffic_pace
		# Same-lane following: use explicit lane identity and lateral separation before braking.
		desired_speed = _get_traffic_following_speed(i, desired_speed, direction)
		if should_stop:
			desired_speed = 0.0
		var current_speed := float(traffic.get_meta("traffic_speed", 0.0))
		var response := 4.8 if desired_speed < current_speed else 1.8
		current_speed = move_toward(current_speed, desired_speed, response * delta)
		traffic.set_meta("traffic_speed", current_speed)
		traffic.set_meta("traffic_target_speed", desired_speed)
		traffic.position.z += current_speed * delta * direction
		if traffic.position.z > 48.0:
			traffic.position.z = -48.0
		elif traffic.position.z < -48.0:
			traffic.position.z = 48.0
	for wheel_pivot in traffic_wheel_pivots:
		var wheel_parent := wheel_pivot.get_parent()
		if wheel_parent != null and not bool(wheel_parent.get_meta("traffic_stopped", false)):
			wheel_pivot.rotation.x += delta * 3.2 * float(wheel_pivot.get_meta("spin_direction", 1.0))


func _physics_process(delta: float) -> void:
	_update_city_buses(delta)
	property_portfolio.advance(delta)
	business_portfolio.advance(delta)
	_update_active_race(delta)
	_update_control_visibility()
	for collectible_node in collectible_nodes:
		if is_instance_valid(collectible_node) and collectible_node.visible:
			collectible_node.rotate_y(delta * 1.35)
	traffic_law_system.tick(delta)
	_check_speed_cameras()
	if is_instance_valid(police_pursuit_system):
		police_pursuit_system.call("set_target", car if driving else player)
	pedestrian_wasted_feedback_timer = maxf(0.0, pedestrian_wasted_feedback_timer - delta)
	if is_instance_valid(emergency_response_system) and not emergency_response_events.is_empty():
		var spawn_position := service_station_positions[0] if not service_station_positions.is_empty() else Vector3(-42.0, 0.0, 42.0)
		while not emergency_response_events.is_empty():
			var emergency_event: Dictionary = emergency_response_events.pop_front()
			if not bool(emergency_response_system.call("dispatch", emergency_event, spawn_position)):
				emergency_response_events.push_front(emergency_event)
				break
	_update_traffic_lights(delta)
	_move_traffic(delta)
	_move_pedestrians(delta)
	vehicle_damage_model.tick(delta)
	if transport_piloting:
		var lift_input := (1.0 if nitro_pressed else 0.0) - (1.0 if brake_pressed else 0.0)
		transport_fleet_director.call("set_transport_controls", throttle_input, steer_input, lift_input)
		var control_state: Dictionary = transport_fleet_director.call("get_control_state")
		if is_instance_valid(transport_pilot_node):
			var transport_target := transport_pilot_node.global_position
			var transport_offset := Vector3(sin(camera_yaw) * 13.0, 6.0, cos(camera_yaw) * 13.0)
			camera.global_position = camera.global_position.lerp(transport_target + transport_offset, 4.0 * delta)
			camera.look_at(transport_target + Vector3.UP * 1.5, Vector3.UP)
		if is_instance_valid(vehicle_status_label):
			vehicle_status_label.text = "%s  •  SPEED %d km/h" % [transport_pilot_kind.to_upper(), int(float(control_state.get("speed", 0.0)) * 3.6)]
		status_label.text = "PILOTING %s  •  SPEED %d km/h" % [transport_pilot_kind.to_upper(), int(float(control_state.get("speed", 0.0)) * 3.6)]
	elif driving:
		var using_nitro := nitro_pressed and throttle_input > 0.0 and nitro_energy > 0.0 and not brake_pressed
		if using_nitro:
			nitro_energy = maxf(0.0, nitro_energy - delta)
		elif not nitro_pressed:
			nitro_energy = minf(3.0, nitro_energy + delta * 0.22)
		if engine_audio and not engine_audio.playing:
			engine_audio.play()
		if exhaust_audio and not exhaust_audio.playing:
			exhaust_audio.play()
		_update_brake_lights(brake_pressed or handbrake_pressed or (throttle_input < 0.0 and speed > 0.5))
		_update_wheel_visuals(delta)
		# Six forward ratios use speed bands with hysteresis to prevent gear hunting.
		engine_shift_cooldown = maxf(0.0, engine_shift_cooldown - delta)
		var absolute_speed := absf(speed)
		var desired_gear := 1
		if absolute_speed > 2.8:
			desired_gear = 2
		if absolute_speed > 5.4:
			desired_gear = 3
		if absolute_speed > 8.0:
			desired_gear = 4
		if absolute_speed > 10.8:
			desired_gear = 5
		if absolute_speed > 13.4:
			desired_gear = 6
		if desired_gear != engine_gear and engine_shift_cooldown <= 0.0:
			engine_gear = desired_gear
			engine_shift_cooldown = 0.32
			if is_instance_valid(gear_shift_audio) and gear_shift_audio.stream != null:
				gear_shift_audio.play()
		var gear_lower := float(engine_gear - 1) * 2.7
		var gear_upper := gear_lower + 3.5
		var gear_load := clampf((absolute_speed - gear_lower) / maxf(gear_upper - gear_lower, 0.1), 0.0, 1.0)
		var throttle_load := clampf(absf(throttle_input), 0.0, 1.0)
		recorded_exhaust_cooldown = maxf(0.0, recorded_exhaust_cooldown - delta)
		if throttle_load > 0.82 and recorded_exhaust_cooldown <= 0.0 and is_instance_valid(recorded_exhaust_audio) and recorded_exhaust_audio.stream != null and not recorded_exhaust_audio.playing:
			recorded_exhaust_audio.play()
			recorded_exhaust_cooldown = 2.4
		engine_rpm = lerpf(900.0, 6900.0, clampf(0.04 + gear_load * 0.58 + throttle_load * 0.24 + (0.12 if using_nitro else 0.0), 0.0, 1.0))
		if engine_audio:
			engine_audio.pitch_scale = clampf(engine_rpm / 2600.0, 0.55, 2.35)
			engine_audio.volume_db = lerpf(-27.0, -17.0, throttle_load)
		if exhaust_audio:
			exhaust_audio.pitch_scale = clampf(engine_rpm / 3400.0, 0.5, 2.0)
			exhaust_audio.volume_db = lerpf(-31.0, -21.0, throttle_load)
		_update_turn_signals(delta)
		_update_reverse_lights(throttle_input < 0.0 and absf(speed) < 5.0)
		var bike_top_speed := 21.0 if using_nitro else 14.5
		var vehicle_top_speed := bike_top_speed if bike_selected else (24.0 if using_nitro else 16.0)
		var target_speed := 0.0 if brake_pressed or handbrake_pressed else (vehicle_top_speed * (1.0 + float(engine_upgrade_level) * 0.08)) if throttle_input > 0.0 else throttle_input * (7.0 if bike_selected else 8.0)
		if vehicle_total_wreck:
			target_speed = 0.0
		elif vehicle_condition <= 0.0:
			target_speed = 3.0 if throttle_input > 0.0 else 0.0
		elif vehicle_condition < 30.0:
			target_speed *= 0.65
		# Emergency limp mode prevents a depleted car from becoming permanently stranded.
		if fuel_level <= 0.0:
			target_speed = 2.4 if throttle_input > 0.0 else 0.0
		var traction_multiplier := 1.0
		if is_instance_valid(weather_controller):
			traction_multiplier = float(weather_controller.call("get_traction_multiplier"))
		var control_assist: Dictionary = vehicle_dynamics_model.call("get_control_assist", speed, traction_multiplier, brake_pressed, throttle_input, drift_pressed, handbrake_pressed)
		var acceleration := (25.0 if handbrake_pressed else (24.0 if brake_pressed else (13.0 if using_nitro else 8.5) if throttle_input != 0.0 else 12.0)) if bike_selected else (32.0 if handbrake_pressed else (28.0 if brake_pressed else (16.0 if using_nitro else 10.0) if throttle_input != 0.0 else 15.0))
		acceleration *= 1.0 + float(driving_skill_level) * 0.035
		acceleration *= traction_multiplier
		if throttle_input > 0.0:
			acceleration *= float(control_assist.get("engine_torque_factor", 1.0))
		if brake_pressed:
			acceleration *= float(control_assist.get("abs_brake_factor", 1.0))
		if throttle_input > 0.0:
			acceleration *= vehicle_fuel_model.get_power_multiplier(fuel_grade_index)
			acceleration *= 1.0 + float(engine_upgrade_level) * 0.12
		var traffic_blocked := false
		for traffic in traffic_cars:
			var local_traffic := car.to_local(traffic.global_position)
			var approaching := local_traffic.z < -1.5 and local_traffic.z > -6.0
			if approaching and absf(local_traffic.x) < 2.35 and absf(speed) > 2.0:
				traffic_blocked = true
				break
		if fuel_level <= 0.0:
			acceleration = 24.0
			status_label.text = "OUT OF FUEL  •  Limp to a service station"
		if traffic_blocked:
			speed = move_toward(speed, 0.0, 24.0 * delta)
		else:
			speed = move_toward(speed, target_speed, acceleration * delta)
		if collision_feedback_timer > 0.0:
			collision_feedback_timer = maxf(0.0, collision_feedback_timer - delta)
		var steering_strength := clampf(absf(speed) / 4.0, 0.0, 1.0)
		var speed_ratio := clampf(absf(speed) / 16.0, 0.0, 1.0)
		var steering_rate := (lerpf(1.12, 0.58, speed_ratio) if bike_selected else lerpf(1.45, 0.82, speed_ratio)) * lerpf(1.0, 0.86, 1.0 - traction_multiplier) * (1.0 + float(driving_skill_level) * 0.025)
		if drift_pressed:
			steering_rate *= 1.28
		if handbrake_pressed:
			steering_rate *= 1.18
		steering_visual = move_toward(steering_visual, steer_input, delta * 5.0)
		car.rotate_y(-steering_visual * steering_strength * delta * steering_rate * signf(speed))
		if bike_selected and is_instance_valid(bike_visual):
			bike_lean_angle = move_toward(bike_lean_angle, -steering_visual * clampf(absf(speed) / 12.0, 0.0, 1.0) * 0.34, delta * 1.8)
			bike_visual.rotation.z = bike_lean_angle
		drift_intensity = move_toward(drift_intensity, 1.0 if (drift_pressed or handbrake_pressed) and absf(speed) > 5.0 and absf(steer_input) > 0.1 else 0.0, delta * 2.8)
		var dynamics_state: Dictionary = vehicle_dynamics_model.call(
			"step",
			delta,
			speed,
			steer_input,
			traction_multiplier,
			brake_pressed,
			throttle_input,
			drift_intensity > 0.1 or handbrake_pressed,
			handbrake_pressed
		)
		var forward_velocity := -car.global_basis.z * speed
		var lateral_velocity := float(dynamics_state.get("lateral_velocity", 0.0))
		car.velocity = forward_velocity + car.global_basis.x * lateral_velocity
		var impact_velocity_before_move := car.velocity
		car.move_and_slide()
		if absf(speed) > 0.1 and fuel_level > 0.0:
			fuel_level = maxf(0.0, fuel_level - delta * (0.018 + absf(speed) * 0.0012) * (1.35 if using_nitro else 1.0) * (1.0 - float(fuel_efficiency_level) * 0.14) * vehicle_fuel_model.get_consumption_multiplier(fuel_grade_index))
		if is_instance_valid(vehicle_status_label):
			var gear_display := "R" if throttle_input < 0.0 else str(engine_gear)
			vehicle_status_label.text = "GEAR %s  •  RPM %d  •  FUEL %d%%  •  CONDITION %d%%" % [gear_display, int(engine_rpm), int(fuel_level), int(vehicle_condition)]
		var impact_detected := false
		var pedestrian_impact_detected := false
		for collision_index in range(car.get_slide_collision_count()):
			var hit := car.get_slide_collision(collision_index)
			var collider := hit.get_collider()
			var horizontal_impact := absf(hit.get_normal().y) < 0.65
			if horizontal_impact and collider != null and collision_feedback_timer <= 0.0:
				var relative_velocity := impact_velocity_before_move - hit.get_collider_velocity()
				if collider is CharacterBody3D and String(collider.name) == "City_Pedestrian":
					_handle_pedestrian_impact(collider as CharacterBody3D, relative_velocity)
					if is_instance_valid(police_pursuit_system):
						police_pursuit_system.call("report_crime", 2.0 if relative_velocity.length() >= 8.0 else 1.0)
					pedestrian_impact_detected = true
					speed *= 0.55
					collision_feedback_timer = 0.8
					impact_detected = true
					break
				var local_contact := car.to_local(hit.get_position())
				var local_normal := car.global_basis.inverse() * hit.get_normal()
				var damage_result: Dictionary = vehicle_damage_model.apply_impact(local_contact, relative_velocity, local_normal)
				if not damage_result.is_empty():
					# Apply a real localized mesh dent to the struck body panel, separate from the damage-state overlay.
					var deformation_result: Dictionary = VehiclePanelDeformation.deform_meshes(car, hit.get_position(), hit.get_normal(), float(damage_result.get("impact_speed", 0.0)), 0.95)
					if OS.is_debug_build() and int(deformation_result.get("vertices", 0)) > 0:
						print("VEHICLE_PANEL_DEFORMATION ", deformation_result)
					if collider is AnimatableBody3D and is_instance_valid(police_pursuit_system):
						police_pursuit_system.call("report_crime", 1.0)
					_spawn_vehicle_collision_feedback(local_contact, local_normal, damage_result)
					vehicle_condition = maxf(0.0, vehicle_condition - float(damage_result.get("condition_loss", 0.0)))
					vehicle_total_wreck = bool(damage_result.get("total_wreck", false))
					_update_vehicle_damage_visuals()
					if vehicle_total_wreck:
						_trigger_vehicle_wreck_presentation(bool(damage_result.get("blast_eligible", false)))
						speed = 0.0
						car.velocity = Vector3.ZERO
					else:
						speed *= 0.25 if collider is AnimatableBody3D else 0.55
						car.velocity = hit.get_normal() * 2.0 if collider is AnimatableBody3D else car.velocity
					collision_feedback_timer = 1.0 if collider is AnimatableBody3D else 0.65
					impact_detected = true
					_save_game_settings()
					break
		if pedestrian_wasted_feedback_timer > 0.0:
			status_label.text = "WASTED  •  Fatal pedestrian incident recorded"
		elif pedestrian_impact_detected:
			status_label.text = "PEDESTRIAN IMPACT  •  Emergency response requested"
		elif collision_feedback_timer > 0.0:
			status_label.text = "COLLISION  •  Vehicle impact detected!"
		elif fuel_level <= 0.0:
			status_label.text = "OUT OF FUEL  •  Limp to a service station"
		elif vehicle_total_wreck:
			status_label.text = "TOTAL WRECK  •  Use SERVICE for recovery tow"
		elif vehicle_condition <= 0.0:
			status_label.text = "ENGINE DAMAGED  •  Visit a service station"
		elif traffic_blocked:
			status_label.text = "TRAFFIC AHEAD  •  Slow down!"
		elif drift_pressed:
			status_label.text = "DRIFTING  •  %d km/h" % int(absf(speed) * 3.6)
		else:
			status_label.text = "DRIVING  •  %d km/h  •  NITRO %.1fs" % [int(absf(speed) * 3.6), nitro_energy]
	else:
		if engine_audio and engine_audio.playing:
			engine_audio.stop()
		if horn_audio and horn_audio.playing:
			horn_audio.stop()
		handbrake_pressed = false
		_update_turn_signals(delta)
		_update_brake_lights(false)
		_update_reverse_lights(false)
		# Move relative to the orbit camera, as in a third-person mobile game.
		var camera_forward := -camera.global_basis.z
		camera_forward.y = 0.0
		camera_forward = camera_forward.normalized()
		var camera_right := camera.global_basis.x
		camera_right.y = 0.0
		camera_right = camera_right.normalized()
		var direction := camera_right * move_dir.x + camera_forward * -move_dir.y
		if direction.length_squared() > 1.0:
			direction = direction.normalized()
		if run_pressed and move_dir.length() > 0.1 and stamina > 0.0:
			stamina = maxf(0.0, stamina - 22.0 * delta)
		else:
			stamina = minf(100.0, stamina + 12.0 * delta)
		if is_instance_valid(stamina_label):
			stamina_label.text = "STAMINA  %d%%" % int(stamina)
		var base_walk_speed: float = float([4.5, 5.0, 4.2][character_index])
		var sprint_speed: float = float([7.0, 8.0, 7.5][character_index])
		var walk_speed: float = sprint_speed if run_pressed and stamina > 0.0 else base_walk_speed
		player.velocity.x = direction.x * walk_speed
		player.velocity.z = direction.z * walk_speed
		if direction.length_squared() > 0.001:
			var target_yaw := atan2(-direction.x, -direction.z)
			player.rotation.y = lerp_angle(player.rotation.y, target_yaw, minf(1.0, delta * 10.0))
		if jump_requested and player.is_on_floor():
			player.velocity.y = 7.2
		jump_requested = false
		player.velocity.y -= 20.0 * delta
		player.move_and_slide()
	var target_fov := camera_base_fov + (clampf(absf(speed) / 24.0, 0.0, 1.0) * 7.0 if driving else 0.0) + (3.0 if driving and nitro_pressed and nitro_energy > 0.0 else 0.0)
	target_fov += story_camera_fov_offset
	camera.fov = lerpf(camera.fov, target_fov, 3.0 * delta)
	if transport_piloting:
		pass
	elif first_person_mode and not driving:
		# Eye-height view. Movement is relative to this camera; the character body
		# turns toward its movement direction in the on-foot controller.
		var eye_position := player.global_position + Vector3(0.0, 1.58, 0.0)
		camera.global_position = camera.global_position.lerp(eye_position, 12.0 * delta)
		camera.global_rotation = Vector3(first_person_pitch, camera_yaw, 0.0)
	else:
		var target := car.global_position if driving else player.global_position
		var base_camera_distance := 8.8 if bike_selected else (11.0 if driving else 9.0)
		var camera_distance := base_camera_distance * camera_zoom
		var orbit_offset := Vector3(
			sin(camera_yaw) * cos(camera_pitch) * camera_distance,
			sin(camera_pitch) * camera_distance + (0.8 if driving else 0.0),
			cos(camera_yaw) * cos(camera_pitch) * camera_distance
		)
		# While driving, rotate the orbit offset with the vehicle so the camera
		# naturally follows behind the car as it turns. Touch orbit remains available.
		if driving:
			orbit_offset = orbit_offset.rotated(Vector3.UP, car.global_rotation.y)
		camera.global_position = camera.global_position.lerp(target + orbit_offset, 5.0 * delta)
		camera.look_at(target + Vector3(0, 0.85 if bike_selected else (1.0 if driving else 1.2), 0), Vector3.UP)