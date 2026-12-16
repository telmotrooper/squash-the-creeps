extends Node

signal faded_out

const MAP_PREFIX := "res://maps/"
const WARMUP_MESH_GROUP := &"scene_warmup_meshes"
const WARMUP_FRAMES := 3

var fade: FadeTransition
var loading_scene := ""
var _warming_up := false

func _ready() -> void:
	_warm_up_initial_scene.call_deferred()

func fade_available() -> bool:
	return is_instance_valid(fade)

func is_warming_up() -> bool:
	return _warming_up

func register_fade(fade_node: FadeTransition) -> void:
	fade = fade_node
	fade.faded_out.connect(faded_out.emit)

func cover_screen() -> void:
	if fade_available():
		fade.cover()

func change_scene(scene_path: String) -> void:
	if loading_scene != "" or _warming_up:
		return
	if not ResourceLoader.exists(scene_path):
		push_error("Could not find scene \"%s\"." % scene_path)
		return
	loading_scene = scene_path
	ResourceLoader.load_threaded_request(loading_scene)

	if fade_available():
		fade_out()
		await faded_out
		fade.show_loading_indicator()
		if DisplayServer.get_name() != "headless" and RenderingServer.render_loop_enabled:
			await RenderingServer.frame_post_draw
			await get_tree().process_frame

	while ResourceLoader.load_threaded_get_status(loading_scene) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame

	var packed_scene: PackedScene = ResourceLoader.load_threaded_get(loading_scene)
	if packed_scene == null:
		loading_scene = ""
		push_error("Could not load scene \"%s\"." % scene_path)
		fade_in()
		return
	await _swap_scene(packed_scene, scene_path)
	loading_scene = ""
	fade_in()

func reload() -> void:
	var current_scene := get_tree().current_scene
	if current_scene == null:
		return
	change_scene(current_scene.scene_file_path)

func fade_out() -> void:
	if fade_available():
		fade.fade_out()

func fade_in() -> void:
	if fade_available():
		fade.fade_in()

func _swap_scene(packed_scene: PackedScene, scene_path: String) -> void:
	var next_scene: Node = packed_scene.instantiate()
	var is_map := scene_path.begins_with(MAP_PREFIX)
	UserInterface.visible = is_map
	if is_map:
		UserInterface.reset_for_map()
		GameState.generate_progress_report(str(next_scene.name))

	var previous_scene := get_tree().current_scene
	get_tree().current_scene = null
	if previous_scene:
		get_tree().root.remove_child(previous_scene)
		previous_scene.queue_free()
	get_tree().root.add_child(next_scene)
	get_tree().current_scene = next_scene

	await _warm_up_scene_meshes()
	get_tree().paused = false

func _warm_up_initial_scene() -> void:
	if loading_scene != "":
		return
	var warmed := await _warm_up_scene_meshes()
	if warmed:
		fade_in()

func _warm_up_scene_meshes() -> bool:
	if not fade_available() or DisplayServer.get_name() == "headless":
		return false
	if not RenderingServer.render_loop_enabled:
		return false
	var tree := get_tree()
	var meshes := tree.get_nodes_in_group(WARMUP_MESH_GROUP)
	var camera := get_viewport().get_camera_3d()
	if meshes.is_empty() or not camera:
		return false

	_warming_up = true
	cover_screen()
	var was_paused := tree.paused
	tree.paused = true
	var camera_transform := camera.get_camera_transform()
	var distance := maxf(camera.near * 2.0, 1.5)
	var mesh_position := camera_transform * Vector3(0, 0, -distance)
	var plane_rotation := Basis(Vector3.RIGHT, PI / 2.0)
	var mesh_basis := camera_transform.basis * plane_rotation
	var warmup_transform := Transform3D(mesh_basis, mesh_position)
	for mesh: MeshInstance3D in meshes:
		if mesh.visible:
			continue
		var original_transform := mesh.transform
		mesh.global_transform = warmup_transform
		mesh.show()
		for frame in range(WARMUP_FRAMES):
			await RenderingServer.frame_post_draw
		mesh.hide()
		mesh.transform = original_transform

	tree.paused = was_paused
	_warming_up = false
	return true
