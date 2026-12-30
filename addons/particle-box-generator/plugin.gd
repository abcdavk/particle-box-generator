@tool
extends EditorPlugin

const MIN_THICKNESS := 0.1
const META_KEY := "generated_particle_box"

var _button: Button


func _enter_tree() -> void:
	_button = Button.new()
	_button.text = "Generate Particle Box"
	_button.tooltip_text = "Create/update GPUParticlesCollisionBox3D from the selected mesh"
	_button.flat = true
	_button.icon = EditorInterface.get_editor_theme().get_icon("GPUParticlesCollisionBox3D", "EditorIcons")
	_button.pressed.connect(_generate)
	add_control_to_container(CONTAINER_SPATIAL_EDITOR_MENU, _button)

	EditorInterface.get_selection().selection_changed.connect(_update_button)
	_update_button()


func _exit_tree() -> void:
	EditorInterface.get_selection().selection_changed.disconnect(_update_button)
	remove_control_from_container(CONTAINER_SPATIAL_EDITOR_MENU, _button)
	_button.queue_free()


func _get_selected_meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node in EditorInterface.get_selection().get_selected_nodes():
		if node is MeshInstance3D and node.mesh != null:
			result.append(node)
	return result


func _update_button() -> void:
	_button.disabled = _get_selected_meshes().is_empty()


func _find_generated(mesh_instance: MeshInstance3D) -> GPUParticlesCollisionBox3D:
	for child in mesh_instance.get_children():
		if child is GPUParticlesCollisionBox3D and child.has_meta(META_KEY):
			return child
	return null


func _generate() -> void:
	var meshes := _get_selected_meshes()
	var root := EditorInterface.get_edited_scene_root()
	if meshes.is_empty() or root == null:
		return

	var undo := get_undo_redo()
	undo.create_action("Generate Particle Box", UndoRedo.MERGE_DISABLE, root)

	for mesh_instance in meshes:
		var aabb := mesh_instance.mesh.get_aabb()
		var size := aabb.size.max(Vector3.ONE * MIN_THICKNESS)
		var center := aabb.get_center()

		if aabb.size.y < MIN_THICKNESS:
			center.y = aabb.end.y - MIN_THICKNESS * 0.5

		var existing := _find_generated(mesh_instance)
		if existing:
			undo.add_do_property(existing, "size", size)
			undo.add_do_property(existing, "position", center)
			undo.add_undo_property(existing, "size", existing.size)
			undo.add_undo_property(existing, "position", existing.position)
		else:
			var box := GPUParticlesCollisionBox3D.new()
			box.name = "ParticleCollisionBox"
			box.size = size
			box.position = center
			box.set_meta(META_KEY, true)

			undo.add_do_method(mesh_instance, "add_child", box, true)
			undo.add_do_method(box, "set_owner", root)
			undo.add_do_reference(box)
			undo.add_undo_method(mesh_instance, "remove_child", box)

	undo.commit_action()
