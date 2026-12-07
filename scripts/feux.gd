class_name Feux
extends Node3D
## Feux d'artifice. Chaque étincelle suit p(t) = p0 + v t + g t² / 2 : une parabole,
## donc exactement la Bézier quadratique du tir de canon (même fonction controle_parabole).
## On dessine pour chaque étincelle le morceau de parabole entre t - 0,35 s et t : une traînée.

const G := Vector3(0.0, -4.0, 0.0)   # gravité adoucie : les étincelles retombent lentement
const DUREE := 1.9


class Gerbe:
	var depart := Vector3.ZERO
	var vitesses := PackedVector3Array()
	var couleur := Color.WHITE
	var age := 0.0
	var retard := 0.0                  # temps de montée de la fusée
	var sol := Vector3.ZERO
	var poignee := Vector3.ZERO


var sons: Sons
var _gerbes: Array[Gerbe] = []
var _im := ImmediateMesh.new()
var _mat_lignes := StandardMaterial3D.new()
var _mat_points := StandardMaterial3D.new()


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 16384.0
	add_child(mi)
	for m in [_mat_lignes, _mat_points]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_points.use_point_size = true
	_mat_points.point_size = 5.0


# Gerbe immédiate (cible qui explose)
func eclater(pos: Vector3, couleur: Color, nb := 36, force := 9.0) -> void:
	var g := Gerbe.new()
	g.depart = pos
	g.couleur = couleur
	for i in nb:
		# Direction au hasard sur la sphère
		var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		g.vitesses.append(d * force * randf_range(0.6, 1.0) + Vector3.UP * 2.0)
	_gerbes.append(g)


# Fusée : monte depuis le sol le long d'une Bézier quadratique, puis éclate
func fusee(sol: Vector3, hauteur: float, couleur: Color) -> void:
	eclater(sol + Vector3.UP * hauteur, couleur, 70, 14.0)
	var g := _gerbes[_gerbes.size() - 1]
	g.retard = 1.0
	g.sol = sol
	g.poignee = sol + Vector3(randf_range(-6, 6), hauteur * 0.6, randf_range(-6, 6))


func _process(delta: float) -> void:
	_im.clear_surfaces()
	var vivantes: Array[Gerbe] = []
	for g in _gerbes:
		if g.retard > 0.0:
			g.retard -= delta
			if g.retard <= 0.0 and sons:
				sons.jouer("impact", 0.55, -6.0)
		else:
			g.age += delta
		if g.age < DUREE:
			vivantes.append(g)
	_gerbes = vivantes
	if _gerbes.is_empty():
		return

	_im.surface_begin(Mesh.PRIMITIVE_LINES, _mat_lignes)
	for g in _gerbes:
		if g.retard > 0.0:
			# Montée : traînée sur la Bézier sol -> poignée -> point d'éclatement
			var s := 1.0 - g.retard
			_segment(Courbes.bezier2(g.sol, g.poignee, g.depart, maxf(s - 0.15, 0.0)),
				Courbes.bezier2(g.sol, g.poignee, g.depart, s), Color(1.0, 0.9, 0.7, 0.9), Color(1.0, 0.9, 0.7, 0.0))
			continue
		var t1 := g.age
		var t0 := maxf(t1 - 0.35, 0.0)
		var alpha := 1.0 - g.age / DUREE
		for v in g.vitesses:
			# Les 3 points de contrôle de la parabole entre t0 et t1
			var p0 := g.depart + v * t0 + 0.5 * G * t0 * t0
			var v0 := v + G * t0
			var ctrl := Courbes.controle_parabole(p0, v0, G, t1 - t0)
			var avant := ctrl[0]
			for k in range(1, 5):
				var p := Courbes.bezier2(ctrl[0], ctrl[1], ctrl[2], k / 4.0)
				_segment(avant, p, Color(g.couleur, alpha * (k - 1) / 4.0), Color(g.couleur, alpha * k / 4.0))
				avant = p
	_im.surface_end()

	_im.surface_begin(Mesh.PRIMITIVE_POINTS, _mat_points)
	for g in _gerbes:
		if g.retard > 0.0:
			_im.surface_set_color(Color(1.0, 0.95, 0.8))
			_im.surface_add_vertex(Courbes.bezier2(g.sol, g.poignee, g.depart, 1.0 - g.retard))
			continue
		var scintille := 0.5 + 0.5 * sin(g.age * 40.0)
		var c := Color(g.couleur.lightened(0.5), (1.0 - g.age / DUREE) * scintille)
		for v in g.vitesses:
			_im.surface_set_color(c)
			_im.surface_add_vertex(g.depart + v * g.age + 0.5 * G * g.age * g.age)
	_im.surface_end()


func _segment(a: Vector3, b: Vector3, ca: Color, cb: Color) -> void:
	_im.surface_set_color(ca)
	_im.surface_add_vertex(a)
	_im.surface_set_color(cb)
	_im.surface_add_vertex(b)
