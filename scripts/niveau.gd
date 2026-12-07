class_name Niveau
## Le niveau autour du circuit. Chaque structure est une courbe de Bézier transformée en objet 3D :
##   phares, arbres, montagnes, nuages, ballons -> révolution d'un profil Bézier cubique
##   arches, spirale, arc-en-ciel, anneaux     -> tube balayé le long d'une Bézier
## Les positions sont données dans le repère du rail (à droite / en haut / devant),
## donc tout suit automatiquement si on modifie le tracé du circuit.

const CREME := Color(0.96, 0.93, 0.86)
const COULEURS: Array[Color] = [Color(1.0, 0.32, 0.55), Color(0.3, 0.85, 1.0), Color(0.55, 0.95, 0.4),
	Color(1.0, 0.7, 0.2), Color(0.7, 0.45, 1.0)]
const Anneau := preload("res://scripts/anneau.gd")
const Ciel := preload("res://scripts/ciel.gd")

const SHADER_RIVIERE := """
shader_type spatial;
render_mode cull_disabled;
uniform float longueur = 40.0;
void fragment() {
	float bord = abs(UV.x - 0.5) * 2.0;
	float courant = sin((UV.y * longueur - TIME * 0.6) * 6.2832 + sin(UV.x * 18.0 + UV.y * 300.0) * 1.2);
	float ecume = smoothstep(0.75, 1.0, courant) * (0.4 + 0.6 * bord);
	vec3 profond = vec3(0.08, 0.32, 0.45);
	vec3 clair = vec3(0.35, 0.7, 0.75);
	ALBEDO = mix(mix(profond, clair, bord * bord), vec3(0.95), ecume * 0.7);
	ROUGHNESS = 0.08;
	METALLIC = 0.2;
	SPECULAR = 0.8;
}
"""

static var riviere := PackedVector3Array()


static func construire(jeu: Node3D, pc: Parcours) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2025
	_riviere(jeu)
	_paysage(jeu, pc, rng)
	_fontaine(jeu, pc)
	_station(jeu, pc)
	_phares(jeu, pc, rng)
	_anneaux(jeu, pc)
	_arches(jeu, pc)
	_drones(jeu, pc, rng)
	_ballons(jeu, pc, rng, 0.63, 0.75, 7, 8.0, 16.0)
	_spirale(jeu, pc)
	_ballons(jeu, pc, rng, 0.87, 0.97, 9, 4.0, 15.0)


static func _sol(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


# +1 si l'intérieur du circuit est à droite du rail, -1 sinon
static func _interieur(pc: Parcours, f: float) -> float:
	var tr := pc.repere(f)
	return signf((pc.centre - tr.origin).dot(tr.basis.x))


static func _cible(jeu: Node3D, pos: Vector3, forme: String, couleur: Color, pts: int, rayon := 1.0) -> Cible:
	var c := Cible.new()
	c.position = pos
	c.forme = forme
	c.couleur = couleur
	c.points = pts
	c.rayon = rayon
	jeu.call("ajouter_cible", c)
	return c


# --- Départ : quai et arche d'entrée --------------------------------------------------------

static func _station(jeu: Node3D, pc: Parcours) -> void:
	var tr := pc.repere(0.0)
	var quai := MeshInstance3D.new()
	var boite := BoxMesh.new()
	boite.size = Vector3(5.0, tr.origin.y, 14.0)
	quai.mesh = boite
	quai.material_override = Structures.matiere(Color(0.55, 0.5, 0.6))
	quai.transform = Transform3D(tr.basis, _sol(tr * Vector3(-3.8, 0.0, 0.0)) + Vector3.UP * tr.origin.y * 0.5)
	jeu.add_child(quai)
	var sommet := _arche(jeu, pc.repere(0.015), 6.0, 7.5, Color(1.0, 0.32, 0.55))
	var titre := Label3D.new()
	titre.text = "CANON & COURBES"
	titre.font_size = 160
	titre.outline_size = 30
	titre.pixel_size = 0.007
	titre.modulate = Color(1.0, 0.95, 0.8)
	titre.transform = Transform3D(pc.repere(0.015).basis, sommet + Vector3.UP * 2.0)
	jeu.add_child(titre)


# Arche au-dessus du rail : une Bézier cubique d'un pied à l'autre.
# Avec P1 et P2 à la hauteur h, le sommet (t = 1/2) est à 3/4 h : on prend h = sommet / 0,75.
static func _arche(jeu: Node3D, tr: Transform3D, demi_largeur: float, au_dessus: float, couleur: Color) -> Vector3:
	var sommet := tr.origin.y + au_dessus
	var p0 := _sol(tr * Vector3(-demi_largeur, 0.0, 0.0))
	var p3 := _sol(tr * Vector3(demi_largeur, 0.0, 0.0))
	var h := sommet / 0.75
	var ctrl: Array[Vector3] = [p0, p0 + Vector3.UP * h, p3 + Vector3.UP * h, p3]
	Structures.objet(jeu, Structures.balayer(Courbes.echantillonner_bezier3(ctrl, 40), 0.6, 12, 0.35),
		Structures.matiere(couleur, 0.2), Vector3.ZERO, true)
	_montrer_controles(jeu, ctrl, couleur)
	return Vector3(tr.origin.x, sommet, tr.origin.z)


static func _montrer_controles(jeu: Node3D, ctrl: Array[Vector3], couleur: Color) -> void:
	var poly := LigneCourbe.new(Color(couleur.lightened(0.4), 0.7))
	poly.add_to_group("courbes_ctrl")
	jeu.add_child(poly)
	poly.tracer(PackedVector3Array(ctrl))
	var pts := LigneCourbe.new(couleur.lightened(0.4), true, 10.0)
	pts.add_to_group("courbes_ctrl")
	jeu.add_child(pts)
	pts.tracer(PackedVector3Array(ctrl))


# --- Zone 1 : phares avec une lanterne au sommet ---------------------------------------------

static func _phares(jeu: Node3D, pc: Parcours, rng: RandomNumberGenerator) -> void:
	for k in 5:
		var f := 0.045 + 0.033 * k
		var tr := pc.repere(f)
		var cote := 1.0 if k % 2 == 0 else -1.0
		var base := _sol(tr * Vector3(cote * rng.randf_range(12.0, 18.0), 0.0, -14.0))
		var h := rng.randf_range(9.0, 15.0)
		_phare(jeu, base, h, COULEURS[k % COULEURS.size()])
		_cible(jeu, base + Vector3.UP * (h + 2.2), "lanterne", COULEURS[(k + 2) % COULEURS.size()], 100, 1.1)


static func _phare(jeu: Node3D, base: Vector3, h: float, couleur: Color) -> void:
	# Profil : large en bas, taille fine, évasé en haut, puis fermé par un plateau
	var ctrl: Array[Vector3] = [Vector3(3.2, 0, 0), Vector3(0.6, h * 0.35, 0), Vector3(0.9, h * 0.8, 0), Vector3(2.0, h, 0)]
	var profil := Courbes.echantillonner_bezier3(ctrl, 18)
	profil.append(Vector3(0.0, h, 0.0))
	Structures.objet(jeu, Structures.revolution(profil, 20), Structures.matiere(CREME), base, true)
	var balcon := TorusMesh.new()
	balcon.inner_radius = 1.9
	balcon.outer_radius = 2.3
	Structures.objet(jeu, balcon, Structures.matiere(couleur, 0.6), base + Vector3.UP * h)
	var monde: Array[Vector3] = []
	for p in ctrl:
		monde.append(base + p)
	_montrer_controles(jeu, monde, couleur)


# --- Zone 2 : anneaux bonus, avec un ballon derrière chacun -----------------------------------

static func _anneaux(jeu: Node3D, pc: Parcours) -> void:
	for k in 3:
		var f := 0.21 + 0.035 * k
		var tr := pc.repere(f)
		var cote := -_interieur(pc, f)   # côté extérieur du virage : loin du rail qui tourne
		var pos := tr * Vector3(cote * 6.0, 5.0 + k, -18.0)
		var oeil := tr.origin + Vector3.UP * 2.2
		var dir := (pos - oeil).normalized()
		var a := Anneau.new()
		a.transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), pos)
		jeu.add_child(a)
		_cible(jeu, pos + dir * 9.0 - Vector3.UP * 1.0, "ballon", COULEURS[k], 120)


# --- Zone 3 : en haut de la côte, des arches avec une cible suspendue --------------------------

static func _arches(jeu: Node3D, pc: Parcours) -> void:
	for k in 3:
		var f := 0.3 + 0.04 * k
		var sommet := _arche(jeu, pc.repere(f), 11.0, 9.5, COULEURS[(k + 1) % COULEURS.size()])
		var c := _cible(jeu, sommet - Vector3.UP * 3.0, "anneau", Color(1.0, 0.85, 0.3), 200)
		c.bercement = 0.8


# --- Zone 4 : la vallée, des drones qui patrouillent sur des B-splines fermées -----------------

static func _drones(jeu: Node3D, pc: Parcours, rng: RandomNumberGenerator) -> void:
	for k in 5:
		var f := 0.47 + 0.032 * k
		var tr := pc.repere(f)
		var cote := 1.0 if k % 2 == 0 else -1.0
		var centre := tr * Vector3(cote * 15.0, 0.0, -20.0)
		var ctrl: Array[Vector3] = []
		for j in 6:
			var a := TAU * j / 6.0
			var p := centre + tr.basis.x * cos(a) * 8.0 - tr.basis.z * sin(a) * 10.0
			p.y = maxf(tr.origin.y, 2.0) + 5.0 + sin(2.0 * a) * 3.0 + rng.randf_range(-1.0, 1.0)
			ctrl.append(p)
		var c := Cible.new()
		c.controles = ctrl
		c.couleur = COULEURS[k % COULEURS.size()]
		c.vitesse = 0.45 + 0.05 * k
		c.points = 150
		jeu.call("ajouter_cible", c)


static func _ballons(jeu: Node3D, pc: Parcours, rng: RandomNumberGenerator, f0: float, f1: float, nb: int, haut: float, loin: float) -> void:
	for k in nb:
		var tr := pc.repere(lerpf(f0, f1, float(k) / nb))
		var pos := Vector3.ZERO
		for _essai in 10:   # on retire au sort si le ballon tombe sur le rail
			pos = tr * Vector3(rng.randf_range(-14.0, 14.0), rng.randf_range(haut, haut + 6.0), -rng.randf_range(loin, loin + 10.0))
			pos.y = maxf(pos.y, 3.0)
			if _distance_au_rail(pc, pos, false) > 5.0:
				break
		var c := _cible(jeu, pos, "ballon", COULEURS[rng.randi() % COULEURS.size()], 100)
		c.bercement = 0.6


# --- Zone 5 : la spirale, une hélice faite d'une chaîne de Bézier ------------------------------

static func _spirale(jeu: Node3D, pc: Parcours) -> void:
	var f := 0.8
	var tr := pc.repere(f)
	var centre := _sol(tr * Vector3(_interieur(pc, f) * 24.0, 0.0, -12.0))
	var helice: Array[Vector3] = []
	for i in 19:
		var a := PI / 3.0 * i
		helice.append(centre + Vector3(cos(a) * 6.5, 2.0 + i * 1.5, sin(a) * 6.5))
	var ctrl := Courbes.chaine_lisse(helice)
	Structures.objet(jeu, Structures.balayer(Courbes.echantillonner_chaine(ctrl, 10), 0.5, 10),
		Structures.matiere(Color(0.7, 0.45, 1.0), 0.3), Vector3.ZERO, true)
	_montrer_controles(jeu, ctrl, Color(0.7, 0.45, 1.0))
	# Colonne centrale (révolution) et lanternes accrochées à l'hélice
	var colonne := Courbes.echantillonner_bezier3([Vector3(3.0, 0, 0), Vector3(0.5, 10, 0), Vector3(0.6, 22, 0), Vector3(1.6, 30, 0)], 20)
	colonne.append(Vector3(0.0, 30.0, 0.0))
	Structures.objet(jeu, Structures.revolution(colonne, 18), Structures.matiere(CREME), centre, true)
	for i in [5, 11, 17]:
		var p: Vector3 = helice[i]
		var dehors := _sol(p - centre).normalized()
		_cible(jeu, p + dehors * 1.9 + Vector3.UP * 0.6, "lanterne", COULEURS[i % COULEURS.size()], 150, 0.9)
	var haut := centre + Vector3.UP * 34.0
	var oeil := tr.origin + Vector3.UP * 2.2
	var a := Anneau.new()
	a.rayon = 3.0
	a.transform = Transform3D(Basis.looking_at(oeil - haut, Vector3.UP), haut)
	jeu.add_child(a)
	_cible(jeu, haut + (haut - oeil).normalized() * 8.0, "ballon", Color(1.0, 0.85, 0.3), 300, 1.3)


# --- Paysage : montagnes, arbres, nuages, arc-en-ciel -----------------------------------------

static func _paysage(jeu: Node3D, pc: Parcours, rng: RandomNumberGenerator) -> void:
	var c := pc.centre

	# Montagnes : un seul profil (dôme qui se creuse vers le sommet), étiré différemment
	var montagne := Structures.revolution(Courbes.echantillonner_bezier3(
		[Vector3(1, 0, 0), Vector3(0.75, 0.25, 0), Vector3(0.3, 1.05, 0), Vector3(0, 1, 0)], 14), 16)
	for i in 16:
		var a := TAU * i / 16.0 + rng.randf_range(-0.1, 0.1)
		var r := rng.randf_range(210.0, 270.0)
		var m := MeshInstance3D.new()
		m.mesh = montagne
		m.material_override = Structures.matiere(Color(0.42, 0.45, 0.65).lerp(Color(0.6, 0.5, 0.7), rng.randf()), 0.0, 0.9)
		var largeur := rng.randf_range(45.0, 80.0)
		m.scale = Vector3(largeur, rng.randf_range(35.0, 70.0), largeur * rng.randf_range(0.7, 1.2))
		m.position = c + Vector3(cos(a) * r, 0.0, sin(a) * r)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jeu.add_child(m)

	# Arbres : un tronc et un feuillage, deux révolutions de Bézier partagées par tous les arbres
	var tronc := Structures.revolution(Courbes.echantillonner_bezier3(
		[Vector3(0.45, 0, 0), Vector3(0.2, 1.0, 0), Vector3(0.25, 2.0, 0), Vector3(0.15, 3.0, 0)], 6), 8)
	var feuillage := Structures.revolution(Courbes.echantillonner_bezier3(
		[Vector3(0.2, 1.6, 0), Vector3(2.8, 2.0, 0), Vector3(1.6, 5.2, 0), Vector3(0, 6.2, 0)], 12), 12)
	var bois := Structures.matiere(Color(0.45, 0.3, 0.22))
	var verts: Array[StandardMaterial3D] = []
	for v in [Color(0.3, 0.7, 0.35), Color(0.45, 0.78, 0.3), Color(0.25, 0.6, 0.45), Color(0.9, 0.55, 0.35)]:
		verts.append(Structures.matiere(v, 0.0, 0.8))
	var plantes := 0
	var essais := 0
	while plantes < 90 and essais < 600:
		essais += 1
		var p := c + Vector3(rng.randf_range(-130.0, 130.0), 0.0, rng.randf_range(-110.0, 110.0))
		if _distance_au_rail(pc, p) < 8.0 or _distance_riviere(p) < 10.0:
			continue
		plantes += 1
		var arbre := Node3D.new()
		arbre.position = p
		arbre.rotation.y = rng.randf() * TAU
		arbre.scale = Vector3.ONE * rng.randf_range(0.8, 1.8)
		jeu.add_child(arbre)
		Structures.objet(arbre, tronc, bois)
		Structures.objet(arbre, feuillage, verts[rng.randi() % verts.size()])

	# Nuages : un profil aplati
	var nuage := Structures.revolution(Courbes.echantillonner_bezier3(
		[Vector3(0, -0.2, 0), Vector3(1.3, -0.3, 0), Vector3(1.1, 0.9, 0), Vector3(0, 0.8, 0)], 10), 14)
	var blanc := Structures.matiere(Color(1.0, 1.0, 1.0), 0.25, 1.0)
	for i in 14:
		var m := MeshInstance3D.new()
		m.mesh = nuage
		m.material_override = blanc
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = c + Vector3(rng.randf_range(-160.0, 160.0), rng.randf_range(45.0, 70.0), rng.randf_range(-160.0, 160.0))
		m.scale = Vector3(rng.randf_range(10.0, 18.0), rng.randf_range(4.0, 6.0), rng.randf_range(7.0, 12.0))
		m.rotation.y = rng.randf() * TAU
		m.add_to_group("nuages")
		jeu.add_child(m)

	# Arc-en-ciel : sept Bézier quadratiques concentriques, en tubes lumineux
	var arc: Array[String] = ["e8455a", "f58a3c", "f5d33c", "5fd35a", "3cb4f5", "5a63e8", "a45ae8"]
	var milieu := c + Vector3(0.0, 0.0, -150.0)
	for i in arc.size():
		var w := 95.0 - i * 2.6
		var ctrl: Array[Vector3] = [milieu - Vector3(w, 0, 0), milieu + Vector3(0, w * 1.1, 0), milieu + Vector3(w, 0, 0)]
		var mat := Structures.matiere(Color.html(arc[i]), 0.9, 1.0)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var tube := Structures.objet(jeu, Structures.balayer(Courbes.echantillonner_bezier2(ctrl, 50), 1.3, 6), mat)
		(tube as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _distance_au_rail(pc: Parcours, p: Vector3, a_plat := true) -> float:
	var proche := INF
	for i in range(0, pc.echant.size(), 3):
		var q := pc.echant[i]
		proche = minf(proche, _sol(q).distance_to(_sol(p)) if a_plat else q.distance_to(p))
	return proche



# --- Rivière : une chaîne de Bézier posée au sol, élargie en ruban ---------------------------

static func _riviere(jeu: Node3D) -> void:
	var pts: Array[Vector3] = [Vector3(-230, 0.08, -125), Vector3(-150, 0.08, -90), Vector3(-95, 0.08, -102),
		Vector3(-45, 0.08, -70), Vector3(0, 0.08, -62), Vector3(45, 0.08, -72), Vector3(100, 0.08, -112),
		Vector3(170, 0.08, -150), Vector3(240, 0.08, -160)]
	riviere = Courbes.echantillonner_chaine(Courbes.chaine_lisse(pts), 16)
	var berge := PackedVector3Array()
	for p in riviere:
		berge.append(p - Vector3.UP * 0.05)
	Structures.objet(jeu, Structures.ruban(berge, 15.0, false), Structures.matiere(Color(0.85, 0.75, 0.55), 0.0, 1.0))
	var eau := Structures.objet(jeu, Structures.ruban(riviere, 9.0, false),
		Structures.shader(SHADER_RIVIERE, {"longueur": 60.0})) as GeometryInstance3D
	eau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _distance_riviere(p: Vector3) -> float:
	var proche := INF
	for i in range(0, riviere.size(), 2):
		proche = minf(proche, _sol(riviere[i]).distance_to(_sol(p)))
	return proche


# --- Fontaine : chaque jet d'eau est une parabole, donc une Bézier quadratique ---------------
# Exactement le même calcul que la trajectoire du boulet (controle_parabole).

static func _fontaine(jeu: Node3D, pc: Parcours) -> void:
	var centre := _sol(pc.repere(0.0) * Vector3(-15.0, 0.0, 5.0))
	var bassin := Courbes.echantillonner_bezier3(
		[Vector3(5.2, 0, 0), Vector3(5.9, 0.5, 0), Vector3(5.6, 1.0, 0), Vector3(5.0, 0.9, 0)], 8)
	bassin.append(Vector3(4.8, 0.4, 0))
	Structures.objet(jeu, Structures.revolution(bassin, 32), Structures.matiere(CREME), centre, true)
	var colonne := Courbes.echantillonner_bezier3(
		[Vector3(1.0, 0, 0), Vector3(0.2, 1.2, 0), Vector3(0.7, 2.3, 0), Vector3(0.0, 2.8, 0)], 10)
	Structures.objet(jeu, Structures.revolution(colonne, 16), Structures.matiere(CREME), centre, true)
	var eau := Structures.shader(Ciel.SHADER_EAU, {"repetition": 4.0, "vitesse": 1.6})
	var nappe := CylinderMesh.new()
	nappe.top_radius = 5.0
	nappe.bottom_radius = 5.0
	nappe.height = 0.05
	Structures.objet(jeu, nappe, eau, centre + Vector3.UP * 0.7)
	var g := Balistique.G
	for k in 12:
		var a := TAU * k / 12.0
		var dehors := Vector3(cos(a), 0.0, sin(a))
		# Grands jets depuis le sommet, petits jets depuis le bord du bassin vers le centre
		var p0 := centre + Vector3.UP * 2.8
		var v := dehors * 2.3 + Vector3.UP * 4.0
		if k % 2 == 1:
			p0 = centre + dehors * 4.8 + Vector3.UP * 0.9
			v = -dehors * 2.6 + Vector3.UP * 5.5
		var duree := Balistique.temps_de_vol(p0, v, 0.75)
		var ctrl := Courbes.controle_parabole(p0, v, g, duree)
		var jet := Structures.objet(jeu, Structures.balayer(Courbes.echantillonner_bezier2(ctrl, 16), 0.08, 6, 0.12), eau) as GeometryInstance3D
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_montrer_controles(jeu, ctrl, Color(0.5, 0.85, 1.0))
