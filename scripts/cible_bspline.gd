extends Node3D
## Cible qui patrouille sur une B-spline cubique fermée.

signal touchee

var controles: Array[Vector3] = []
var vitesse := 0.35   # segments parcourus par seconde
var couleur := Color(0.9, 0.25, 0.65)

var _s := 0.0
var _corps := StaticBody3D.new()
var _mat := StandardMaterial3D.new()
var _flash := 0.0


func _ready() -> void:
	var chemin := LigneCourbe.new(couleur)
	add_child(chemin)
	chemin.tracer(Courbes.bspline(controles, 20, true))

	var polygone := PackedVector3Array(controles)
	polygone.append(controles[0])
	var trace_poly := LigneCourbe.new(Color(couleur, 0.3))
	add_child(trace_poly)
	trace_poly.tracer(polygone)
	var points := LigneCourbe.new(Color(couleur, 0.8), true, 9.0)
	add_child(points)
	points.tracer(PackedVector3Array(controles))

	add_child(_corps)
	_corps.set_meta("cible", self)
	var forme := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.9
	forme.shape = sphere
	_corps.add_child(forme)
	var anneau := TorusMesh.new()
	anneau.inner_radius = 0.55
	anneau.outer_radius = 0.9
	var centre := SphereMesh.new()
	centre.radius = 0.35
	centre.height = 0.7
	_mat.albedo_color = couleur
	_mat.emission_enabled = true
	_mat.emission = couleur
	for m in [anneau, centre]:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = _mat
		_corps.add_child(mi)
	_corps.get_child(1).rotation_degrees.z = 90.0
	_s = randf() * controles.size()


func _physics_process(delta: float) -> void:
	_s = fmod(_s + vitesse * delta, controles.size())
	var pos := Courbes.bspline_point(controles, _s, true)
	var devant := Courbes.bspline_point(controles, fmod(_s + 0.05, controles.size()), true)
	_corps.global_position = pos
	if not pos.is_equal_approx(devant):
		_corps.look_at(devant)
	_flash = maxf(_flash - delta * 2.5, 0.0)
	_mat.emission_energy_multiplier = 0.3 + _flash * 6.0
	_corps.scale = Vector3.ONE * (1.0 + _flash * 0.6)


func touche() -> void:
	_flash = 1.0
	touchee.emit()
