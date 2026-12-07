extends Node3D
## Le ciel, entièrement fait de courbes :
##   aurores        : rubans balayés le long de chaînes de Bézier, qui ondulent
##   oiseaux        : ailes = Bézier quadratiques en tube, vols qui suivent des B-splines fermées
##   montgolfières  : enveloppe = profil de Bézier cubique en révolution, trajet en B-spline
##   îles volantes  : rocher et pelouse en révolution, cascade = tube le long d'une Bézier
##   étoiles filantes : Bézier quadratiques parcourues en quelques dixièmes de seconde

const SHADER_AURORE := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 haut : source_color;
uniform vec3 bas : source_color;
uniform float decalage = 0.0;
void vertex() {
	VERTEX.y += sin(UV.y * 20.0 + TIME * 0.7 + decalage) * 4.0 * (1.0 - UV.x);
	VERTEX.x += sin(UV.y * 9.0 + TIME * 0.4 + decalage) * 3.0;
}
void fragment() {
	float v = UV.x;
	float rayures = 0.55 + 0.45 * sin(UV.y * 160.0 + TIME * 1.5 + decalage);
	float a = smoothstep(0.0, 0.2, v) * (1.0 - v) * rayures;
	a *= smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
	ALBEDO = mix(haut, bas, v) * 1.6;
	ALPHA = a * 0.8;
}
"""

const SHADER_RAYURES := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 a : source_color;
uniform vec3 b : source_color;
void fragment() {
	float quartier = step(0.5, fract(UV.x * 6.0));
	float bande = step(0.68, UV.y) * step(UV.y, 0.76);
	ALBEDO = mix(mix(a, b, quartier), vec3(1.0, 0.92, 0.65), bande);
	ROUGHNESS = 0.55;
}
"""

const SHADER_EAU := """
shader_type spatial;
render_mode cull_disabled, unshaded, shadows_disabled;
uniform vec3 couleur : source_color = vec3(0.55, 0.85, 1.0);
uniform float vitesse = 1.5;
uniform float repetition = 12.0;
void fragment() {
	float r = sin((UV.y * repetition - TIME * vitesse) * 6.2832 + sin(UV.x * 25.0) * 0.8);
	float ecume = smoothstep(0.6, 1.0, r);
	ALBEDO = mix(couleur, vec3(1.0), ecume * 0.8);
	ALPHA = 0.55 + 0.35 * ecume;
}
"""

const PALETTE: Array[Color] = [Color(1.0, 0.35, 0.45), Color(1.0, 0.75, 0.25), Color(0.35, 0.75, 1.0),
	Color(0.6, 0.4, 1.0), Color(0.3, 0.85, 0.55), Color(1.0, 0.95, 0.9)]


class Vol:
	var controles: Array[Vector3] = []
	var s := 0.0
	var vitesse := 0.1
	var membres: Array[Node3D] = []      # oiseaux ou montgolfière
	var ailes: Array[Node3D] = []
	var decalages: Array[Vector3] = []


var centre := Vector3.ZERO
var _vols: Array[Vol] = []
var _iles: Array[Node3D] = []
var _t := 0.0
var _prochaine_etoile := 2.0
var _rng := RandomNumberGenerator.new()


func _init(c: Vector3) -> void:
	centre = c


func _ready() -> void:
	_rng.seed = 77
	_aurores()
	_oiseaux()
	_montgolfieres()
	_iles_volantes()


func _anneau_de_points(nb: int, rayon: float, y: float, ecart_y: float, depart := 0.0) -> Array[Vector3]:
	var res: Array[Vector3] = []
	for i in nb:
		var a := depart + TAU * i / nb
		var r := rayon * _rng.randf_range(0.75, 1.25)
		res.append(centre + Vector3(cos(a) * r, y + _rng.randf_range(-ecart_y, ecart_y), sin(a) * r))
	return res


# --- Aurores -----------------------------------------------------------------------------

func _aurores() -> void:
	var couleurs := [[Color(0.3, 1.0, 0.7), Color(0.2, 0.4, 1.0)], [Color(1.0, 0.4, 0.8), Color(0.5, 0.2, 1.0)],
		[Color(0.4, 0.9, 1.0), Color(0.3, 1.0, 0.5)], [Color(1.0, 0.7, 0.3), Color(1.0, 0.3, 0.5)]]
	for k in 4:
		var a0 := TAU * k / 4.0 + 0.4
		var pts: Array[Vector3] = []
		for i in 6:
			var a := a0 + i * 0.22
			var r := 175.0 + 25.0 * sin(i * 1.7 + k)
			pts.append(centre + Vector3(cos(a) * r, 85.0 + 12.0 * sin(i * 1.3 + k * 2.0), sin(a) * r))
		var chemin := Courbes.echantillonner_chaine(Courbes.chaine_lisse(pts), 24)
		var mat := Structures.shader(SHADER_AURORE, {"haut": couleurs[k][0], "bas": couleurs[k][1], "decalage": k * 1.7})
		var mi := Structures.objet(self, Structures.ruban(chemin, 45.0), mat) as GeometryInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Oiseaux -----------------------------------------------------------------------------

func _oiseaux() -> void:
	# Une aile : Bézier quadratique (épaule -> coude levé -> pointe), tube qui s'affine
	var aile := Structures.balayer(Courbes.echantillonner_bezier2(
		[Vector3.ZERO, Vector3(0.6, 0.3, 0.1), Vector3(1.4, -0.05, 0.35)], 8), 0.13, 5, 0.015)
	var corps := Structures.revolution(Courbes.echantillonner_bezier3(
		[Vector3(0, -0.5, 0), Vector3(0.22, -0.3, 0), Vector3(0.18, 0.3, 0), Vector3(0, 0.55, 0)], 8), 6)
	var sombre := Structures.matiere(Color(0.16, 0.12, 0.22), 0.0, 0.9)
	for v in 4:
		var vol := Vol.new()
		vol.controles = _anneau_de_points(6, _rng.randf_range(45.0, 95.0), _rng.randf_range(22.0, 38.0), 6.0, v * 1.3)
		vol.vitesse = _rng.randf_range(0.12, 0.18)
		vol.s = _rng.randf() * 6.0
		for k in 7:
			var oiseau := Node3D.new()
			add_child(oiseau)
			var c := MeshInstance3D.new()
			c.mesh = corps
			c.material_override = sombre
			c.rotation_degrees.x = -90.0
			oiseau.add_child(c)
			for cote in [1.0, -1.0]:
				var pivot := Node3D.new()
				oiseau.add_child(pivot)
				var m := MeshInstance3D.new()
				m.mesh = aile
				m.material_override = sombre
				m.scale = Vector3(cote, 1.0, 1.0)
				pivot.add_child(m)
				vol.ailes.append(pivot)
			oiseau.scale = Vector3.ONE * 1.4
			vol.membres.append(oiseau)
			# Formation en V derrière le chef de file
			var rang := (k + 1) / 2
			var cote_v := 1.0 if k % 2 == 1 else -1.0
			vol.decalages.append(Vector3(cote_v * rang * 2.2, -rang * 0.3, rang * 2.4))
		_vols.append(vol)


# --- Montgolfières -------------------------------------------------------------------------

func _montgolfieres() -> void:
	# Enveloppe : bouche étroite en bas, gros ventre, sommet arrondi (4 points de contrôle)
	var enveloppe := Structures.revolution(Courbes.echantillonner_bezier3(
		[Vector3(0.9, 0, 0), Vector3(4.6, 2.2, 0), Vector3(5.0, 8.6, 0), Vector3(0.0, 9.2, 0)], 24), 24)
	var nacelle := BoxMesh.new()
	nacelle.size = Vector3(1.4, 1.0, 1.4)
	var osier := Structures.matiere(Color(0.6, 0.42, 0.25), 0.0, 1.0)
	var flamme := Structures.matiere(Color(1.0, 0.6, 0.2), 4.0)
	for k in 5:
		var vol := Vol.new()
		vol.controles = _anneau_de_points(5, _rng.randf_range(60.0, 120.0), _rng.randf_range(30.0, 48.0), 8.0, k * 1.25)
		vol.vitesse = _rng.randf_range(0.02, 0.035)
		vol.s = _rng.randf() * 5.0
		var ballon := Node3D.new()
		add_child(ballon)
		var a := PALETTE[k % PALETTE.size()]
		var b := PALETTE[(k + 2) % PALETTE.size()]
		Structures.objet(ballon, enveloppe, Structures.shader(SHADER_RAYURES, {"a": a, "b": b}), Vector3(0.0, 0.0, 0.0))
		Structures.objet(ballon, nacelle, osier, Vector3(0.0, -3.2, 0.0))
		var feu := SphereMesh.new()
		feu.radius = 0.35
		feu.height = 0.7
		Structures.objet(ballon, feu, flamme, Vector3(0.0, -0.6, 0.0))
		var cordes := LigneCourbe.new(Color(0.3, 0.25, 0.2))
		cordes.top_level = false
		ballon.add_child(cordes)
		var segments := PackedVector3Array()
		for coin in [Vector3(0.65, -2.7, 0.65), Vector3(-0.65, -2.7, 0.65), Vector3(-0.65, -2.7, -0.65), Vector3(0.65, -2.7, -0.65)]:
			segments.append(coin)
			segments.append(Vector3(coin.x, 0.0, coin.z) * 1.3)
			segments.append(coin)
		cordes.tracer(segments)
		ballon.scale = Vector3.ONE * _rng.randf_range(1.0, 1.5)
		vol.membres.append(ballon)
		vol.decalages.append(Vector3.ZERO)
		_vols.append(vol)


# --- Îles volantes ------------------------------------------------------------------------

func _iles_volantes() -> void:
	var roche := Courbes.echantillonner_bezier3(
		[Vector3(0.3, -16, 0), Vector3(3.0, -11, 0), Vector3(12.0, -5, 0), Vector3(10.5, 0, 0)], 16)
	roche.append(Vector3(0.0, 0.2, 0.0))
	var pelouse := Courbes.echantillonner_bezier3(
		[Vector3(11.0, -0.6, 0), Vector3(11.0, 0.9, 0), Vector3(5.0, 1.6, 0), Vector3(0.0, 1.7, 0)], 10)
	var sapin := Courbes.echantillonner_bezier3(
		[Vector3(1.8, 0, 0), Vector3(1.2, 1.5, 0), Vector3(0.3, 3.5, 0), Vector3(0.0, 5.5, 0)], 8)
	var m_roche := Structures.matiere(Color(0.55, 0.45, 0.5), 0.0, 1.0)
	var m_herbe := Structures.matiere(Color(0.4, 0.75, 0.4), 0.0, 0.9)
	var m_sapin := Structures.matiere(Color(0.2, 0.5, 0.4), 0.0, 0.9)
	var m_eau := Structures.shader(SHADER_EAU, {"repetition": 10.0, "vitesse": 2.0})
	(m_eau as ShaderMaterial).render_priority = 1
	var mesh_roche := Structures.revolution(roche, 16)
	var mesh_pelouse := Structures.revolution(pelouse, 16)
	var mesh_sapin := Structures.revolution(sapin, 8)
	for k in 3:
		var ile := Node3D.new()
		var a := TAU * k / 3.0 + 0.9
		ile.position = centre + Vector3(cos(a) * 135.0, 52.0 + k * 9.0, sin(a) * 135.0)
		ile.scale = Vector3.ONE * (1.0 + 0.3 * k)
		add_child(ile)
		Structures.objet(ile, mesh_roche, m_roche)
		Structures.objet(ile, mesh_pelouse, m_herbe)
		for i in 5:
			var p := Vector3(_rng.randf_range(-6.0, 6.0), 1.4, _rng.randf_range(-6.0, 6.0))
			var s := Structures.objet(ile, mesh_sapin, m_sapin, p)
			s.scale = Vector3.ONE * _rng.randf_range(0.6, 1.2)
		# Cascade : un tube aplati qui part du bord, s'avance puis tombe (Bézier cubique)
		var cascade := Courbes.echantillonner_bezier3(
			[Vector3(9.5, 0.6, 0), Vector3(14.0, 0.6, 0), Vector3(15.0, -8.0, 0), Vector3(15.0, -45.0, 0)], 30)
		var eau := Structures.objet(ile, Structures.balayer(cascade, 1.0, 10, 2.2), m_eau) as GeometryInstance3D
		eau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eau.scale = Vector3(1.0, 1.0, 0.45)
		_iles.append(ile)


# --- Animation ----------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	for vol in _vols:
		var n := vol.controles.size()
		vol.s = fmod(vol.s + vol.vitesse * delta, n)
		var p := Courbes.bspline_point(vol.controles, vol.s, true)
		var devant := Courbes.bspline_point(vol.controles, fmod(vol.s + 0.05, n), true)
		var base := Transform3D(Basis.looking_at(devant - p, Vector3.UP), p)
		for i in vol.membres.size():
			var m := vol.membres[i]
			var balancement := Vector3.UP * sin(_t * 1.3 + i) * (0.3 if vol.ailes.size() > 0 else 1.2)
			m.global_position = base * vol.decalages[i] + balancement
			if vol.ailes.size() > 0:
				m.global_basis = base.basis.scaled(Vector3.ONE * 1.4)
			else:
				m.rotation.y = _t * 0.1
	for vol in _vols:
		for j in vol.ailes.size():
			var cote := 1.0 if j % 2 == 0 else -1.0
			vol.ailes[j].rotation.z = cote * sin(_t * 9.0 + j / 2) * 0.55
	for k in _iles.size():
		_iles[k].position.y += sin(_t * 0.4 + k * 2.0) * delta * 0.8
		_iles[k].rotation.y += delta * 0.02

	_prochaine_etoile -= delta
	if _prochaine_etoile < 0.0:
		_prochaine_etoile = _rng.randf_range(1.5, 4.5)
		_etoile_filante()


func _etoile_filante() -> void:
	var a := _rng.randf() * TAU
	var debut := centre + Vector3(cos(a) * 170.0, _rng.randf_range(95.0, 130.0), sin(a) * 170.0)
	var direction := Vector3(cos(a + PI * 0.6), 0.0, sin(a + PI * 0.6))
	var fin := debut + direction * 140.0 - Vector3.UP * 45.0
	var milieu := (debut + fin) * 0.5 + Vector3.UP * 25.0
	var trace := LigneCourbe.new(Color(1.0, 0.95, 0.8))
	add_child(trace)
	var tw := trace.create_tween()
	tw.tween_method(_tracer_etoile.bind(trace, debut, milieu, fin), 0.0, 1.25, 1.1)
	tw.tween_callback(trace.queue_free)


# La traînée = le morceau de Bézier entre s - 0,25 et s
func _tracer_etoile(s: float, trace: LigneCourbe, debut: Vector3, milieu: Vector3, fin: Vector3) -> void:
	var pts := PackedVector3Array()
	for i in 13:
		var u := clampf(s - 0.25 + 0.25 * i / 12.0, 0.0, 1.0)
		pts.append(Courbes.bezier2(debut, milieu, fin, u))
	trace.tracer(pts)
