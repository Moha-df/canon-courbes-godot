class_name Cible
extends Node3D
## Cible : patrouille sur une B-spline cubique fermée (si on lui donne des points de contrôle),
## sinon reste en place en flottant. Trois formes : anneau, ballon, lanterne.
## Le ballon et la lanterne sont des profils de Bézier cubiques qu'on fait tourner (révolution).

signal touchee(cible: Node3D, boulet: Node3D)

var controles: Array[Vector3] = []
var vitesse := 0.35      # segments parcourus par seconde
var couleur := Color(0.9, 0.25, 0.65)
var forme := "anneau"
var points := 100
var rayon := 1.0
var bercement := 0.35    # amplitude du flottement (cibles fixes)
var reapparait := false
var detruite := false

static var _maillages := {}

var _s := 0.0
var _t := 0.0
var _phase := 0.0
var _corps := StaticBody3D.new()
var _visuel := Node3D.new()
var _mat := StandardMaterial3D.new()
var _flash := 0.0
var _echelle := 1.0


func _ready() -> void:
	if controles.size() >= 3:
		var chemin := LigneCourbe.new(Color(couleur, 0.55))
		chemin.add_to_group("courbes")
		add_child(chemin)
		chemin.tracer(Courbes.bspline(controles, 20, true))
		var polygone := PackedVector3Array(controles)
		polygone.append(controles[0])
		var trace_poly := LigneCourbe.new(Color(couleur, 0.3))
		trace_poly.add_to_group("courbes_ctrl")
		add_child(trace_poly)
		trace_poly.tracer(polygone)
		var pts := LigneCourbe.new(Color(couleur, 0.8), true, 9.0)
		pts.add_to_group("courbes_ctrl")
		add_child(pts)
		pts.tracer(PackedVector3Array(controles))
		_s = randf() * controles.size()

	add_child(_corps)
	_corps.set_meta("cible", self)
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = rayon
	collision.shape = sphere
	_corps.add_child(collision)
	_corps.add_child(_visuel)

	_mat.albedo_color = couleur
	_mat.emission_enabled = true
	_mat.emission = couleur
	_mat.roughness = 0.3
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	match forme:
		"ballon":
			_ajouter(_maillage("ballon"), _mat)
			_ajouter(_maillage("ficelle"), Structures.matiere(Color(0.95, 0.95, 0.95)))
		"lanterne":
			_ajouter(_maillage("lanterne"), _mat)
			var ceinture := TorusMesh.new()
			ceinture.inner_radius = 0.95
			ceinture.outer_radius = 1.15
			_ajouter(ceinture, Structures.matiere(Color(1.0, 0.85, 0.4), 1.5))
		_:
			var anneau := TorusMesh.new()
			anneau.inner_radius = 0.55
			anneau.outer_radius = 0.95
			var centre := SphereMesh.new()
			centre.radius = 0.35
			centre.height = 0.7
			var mi := _ajouter(anneau, _mat)
			mi.rotation_degrees.x = 90.0
			_ajouter(centre, _mat)
	_visuel.scale = Vector3.ONE * rayon
	_phase = randf() * TAU


func _ajouter(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	_visuel.add_child(mi)
	return mi


# Les maillages sont calculés une seule fois puis partagés par toutes les cibles.
static func _maillage(nom: String) -> Mesh:
	if not _maillages.has(nom):
		var m: Mesh
		match nom:
			"ballon":
				# Profil (x = rayon, y = hauteur) : noeud en bas, gros ventre, sommet arrondi
				m = Structures.revolution(Courbes.echantillonner_bezier3(
					[Vector3(0.08, -0.95, 0), Vector3(1.35, -0.55, 0), Vector3(1.1, 1.15, 0), Vector3(0.0, 1.0, 0)], 18), 18)
			"lanterne":
				m = Structures.revolution(Courbes.echantillonner_bezier3(
					[Vector3(0.0, -0.9, 0), Vector3(1.5, -0.7, 0), Vector3(1.5, 0.7, 0), Vector3(0.0, 0.9, 0)], 16), 16)
			"ficelle":
				m = Structures.balayer(Courbes.echantillonner_bezier3(
					[Vector3(0, -0.95, 0), Vector3(0.4, -1.6, 0), Vector3(-0.4, -2.3, 0), Vector3(0.1, -3.0, 0)], 12), 0.025, 4)
		_maillages[nom] = m
	return _maillages[nom]


func centre() -> Vector3:
	return _corps.global_position


func _physics_process(delta: float) -> void:
	_t += delta
	if controles.size() >= 3:
		_s = fmod(_s + vitesse * delta, controles.size())
		var pos := Courbes.bspline_point(controles, _s, true)
		var devant := Courbes.bspline_point(controles, fmod(_s + 0.05, controles.size()), true)
		_corps.global_position = pos
		if not pos.is_equal_approx(devant):
			_corps.look_at(devant)
	else:
		_corps.position = Vector3(0.0, sin(_t * 1.6 + _phase) * bercement, 0.0)
		_corps.rotation.y = _t * 0.7 + _phase
	_flash = maxf(_flash - delta * 2.5, 0.0)
	_mat.emission_energy_multiplier = 0.35 + _flash * 6.0 + 0.15 * sin(_t * 4.0 + _phase)
	_visuel.scale = Vector3.ONE * rayon * maxf(_echelle * (1.0 + _flash * 0.5), 0.01)


func touche(boulet: Node3D = null) -> void:
	if detruite:
		return
	detruite = true
	_flash = 1.0
	_corps.collision_layer = 0
	touchee.emit(self, boulet)
	# Gerbe d'étincelles : chacune suit une parabole (Bézier quadratique), voir feux.gd
	get_tree().call_group("jeu", "etincelles", centre(), couleur)
	var tw := create_tween()
	tw.tween_property(self, "_echelle", 1.5, 0.07)
	tw.tween_property(self, "_echelle", 0.0, 0.15)
	tw.tween_callback(func(): _corps.visible = false)
	if reapparait:
		tw.tween_interval(3.0)
		tw.tween_callback(_revivre)
		tw.tween_property(self, "_echelle", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _revivre() -> void:
	detruite = false
	_corps.visible = true
	_corps.collision_layer = 1
