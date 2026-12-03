extends Node3D
## Boulet : intégré pas à pas avec la même physique que l'aperçu.

var vitesse := Vector3.ZERO
var frottement := 0.0
var _vie := 8.0
var _arrete := false
var _sillage := LigneCourbe.new(Color(1.0, 1.0, 1.0, 0.7))
var _points := PackedVector3Array()
var _boule := MeshInstance3D.new()


func _ready() -> void:
	var s := SphereMesh.new()
	s.radius = 0.15
	s.height = 0.3
	_boule.mesh = s
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.5, 0.85, 1.0)
	mat.emission_energy_multiplier = 2.0
	_boule.material_override = mat
	add_child(_boule)
	add_child(_sillage)


func lancer(pos: Vector3, vit: Vector3, k: float) -> void:
	global_position = pos
	vitesse = vit
	frottement = k
	_points.append(pos)


func _physics_process(delta: float) -> void:
	if _arrete:
		return
	var depart := global_position
	var a := Balistique.acceleration(vitesse, frottement)
	var arrivee := depart + vitesse * delta + 0.5 * a * delta * delta
	vitesse += a * delta

	# Rayon entre deux positions : pas de boulet qui traverse une cible fine
	var requete := PhysicsRayQueryParameters3D.create(depart, arrivee, 1)
	var impact := get_world_3d().direct_space_state.intersect_ray(requete)
	if impact:
		_toucher(impact.position, impact.collider)
		return

	global_position = arrivee
	_points.append(arrivee)
	_sillage.tracer(_points)
	_vie -= delta
	if _vie < 0.0:
		queue_free()


func _toucher(pos: Vector3, objet: Object) -> void:
	_arrete = true
	_points.append(pos)
	_sillage.tracer(_points)
	_boule.visible = false
	if objet.has_meta("cible"):
		objet.get_meta("cible").touche()

	var eclat := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	eclat.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.7, 0.95, 1.0, 0.8)
	eclat.material_override = mat
	get_tree().current_scene.add_child(eclat)
	eclat.global_position = pos
	var tw := eclat.create_tween().set_parallel()
	tw.tween_property(eclat, "scale", Vector3.ONE * 3.0, 0.4).from(Vector3.ONE * 0.2)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.4)
	tw.chain().tween_callback(eclat.queue_free)
	get_tree().create_timer(2.0).timeout.connect(queue_free)
