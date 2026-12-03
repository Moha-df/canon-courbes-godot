extends Node3D
## Canon tenu par le joueur : aperçu de la trajectoire, tir et recul.

const Boulet := preload("res://scripts/boulet.gd")
const K_AIR := 0.012

var vitesse := 32.0
var frottement := 0.0
var controles: Array[Vector3] = []

var _tube := Node3D.new()
var _bouche := Marker3D.new()
var _apercu := LigneCourbe.new(Color(0.55, 0.95, 1.0), true, 6.0)
var _polygone := LigneCourbe.new(Color(1.0, 1.0, 1.0, 0.35))
var _sans_frottement := LigneCourbe.new(Color(1.0, 1.0, 1.0, 0.35), true, 3.0)
var _marqueurs: Array[MeshInstance3D] = []

# Profil du recul : montée brève puis retour amorti
var _recul := Curve.new()
var _t_recul := 1.0


func _ready() -> void:
	add_child(_tube)
	var cylindre := CylinderMesh.new()
	cylindre.top_radius = 0.07
	cylindre.bottom_radius = 0.12
	cylindre.height = 1.0
	var tube := MeshInstance3D.new()
	tube.mesh = cylindre
	tube.rotation_degrees.x = -90.0
	tube.position.z = -0.5
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.22, 0.27, 0.36)
	metal.metallic = 0.8
	metal.roughness = 0.35
	tube.material_override = metal
	_tube.add_child(tube)
	_bouche.position.z = -1.0
	_tube.add_child(_bouche)

	add_child(_apercu)
	add_child(_polygone)
	add_child(_sans_frottement)
	var boule := SphereMesh.new()
	boule.radius = 0.12
	boule.height = 0.24
	var blanc := StandardMaterial3D.new()
	blanc.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blanc.albedo_color = Color(1.0, 1.0, 1.0, 0.8)
	blanc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 40:
		var m := MeshInstance3D.new()
		m.mesh = boule
		m.material_override = blanc
		m.top_level = true
		add_child(m)
		_marqueurs.append(m)

	_recul.add_point(Vector2(0.0, 0.0))
	_recul.add_point(Vector2(0.1, 1.0))
	_recul.add_point(Vector2(1.0, 0.0))


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT: tirer()
			MOUSE_BUTTON_WHEEL_UP: vitesse = minf(vitesse + 2.0, 60.0)
			MOUSE_BUTTON_WHEEL_DOWN: vitesse = maxf(vitesse - 2.0, 10.0)
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_F:
		frottement = K_AIR if frottement == 0.0 else 0.0


func tirer() -> void:
	var b := Boulet.new()
	get_tree().current_scene.add_child(b)
	b.lancer(_bouche.global_position, _direction() * vitesse, frottement)
	_t_recul = 0.0


func _direction() -> Vector3:
	return -global_transform.basis.z


func _process(delta: float) -> void:
	_t_recul = minf(_t_recul + delta / 0.35, 1.0)
	_tube.position.z = _recul.sample(_t_recul) * 0.3
	_mettre_a_jour_apercu()


func _mettre_a_jour_apercu() -> void:
	var p0 := _bouche.global_position
	var v := _direction() * vitesse
	var duree := Balistique.temps_de_vol(p0, v, 0.0)
	var parabole := Courbes.controle_parabole(p0, v, Balistique.G, duree)
	if frottement == 0.0:
		# Sans frottement : formule exacte, 3 points de contrôle suffisent
		controles = parabole
		_apercu.tracer(Courbes.echantillonner_bezier2(controles, 60))
		_sans_frottement.tracer(PackedVector3Array())
	else:
		# Avec frottement : pas de formule fermée, on simule puis on lisse
		var simu := Balistique.simuler(p0, v, frottement, 6.0, 12)
		controles = Courbes.serrer(simu)
		_apercu.tracer(Courbes.bspline(controles, 6))
		_sans_frottement.tracer(Courbes.echantillonner_bezier2(parabole, 60))
	_polygone.tracer(PackedVector3Array(controles))
	var oeil := get_viewport().get_camera_3d().global_position
	for i in _marqueurs.size():
		_marqueurs[i].visible = i < controles.size() and oeil.distance_to(controles[i]) > 3.0
		if _marqueurs[i].visible:
			_marqueurs[i].global_position = controles[i]
