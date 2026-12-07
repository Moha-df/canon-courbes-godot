class_name Parcours
extends Node3D
## Le circuit du wagon : une chaîne fermée de Bézier cubiques qui passe par des points de passage.
## On l'échantillonne une fois, on mesure la longueur cumulée, et on s'en sert pour avancer
## à vitesse réglable (en mètres, pas en paramètre t) et pour construire les rails.

var passages: Array[Vector3] = []
var controles: Array[Vector3] = []
var echant := PackedVector3Array()
var longueurs := PackedFloat32Array()   # longueurs[i] = distance parcourue jusqu'à echant[i]
var longueur := 0.0
var centre := Vector3.ZERO
var hauteur_moyenne := 0.0


func _init(points: Array[Vector3]) -> void:
	passages = points
	controles = Courbes.chaine_lisse(points, true)
	echant = Courbes.echantillonner_chaine(controles, 24)
	longueurs.append(0.0)
	for i in range(1, echant.size()):
		longueur += echant[i].distance_to(echant[i - 1])
		longueurs.append(longueur)
	for p in points:
		centre += p / points.size()
	hauteur_moyenne = centre.y
	centre.y = 0.0


# Point situé à la distance d (en mètres) depuis le départ : on cherche l'échantillon
# par dichotomie dans les longueurs cumulées, puis on interpole entre deux échantillons.
func point_a(d: float) -> Vector3:
	d = fposmod(d, longueur)
	var i := clampi(longueurs.bsearch(d) - 1, 0, echant.size() - 2)
	var seg := longueurs[i + 1] - longueurs[i]
	var f := 0.0 if seg <= 0.0 else (d - longueurs[i]) / seg
	return echant[i].lerp(echant[i + 1], f)


func tangente_a(d: float) -> Vector3:
	return (point_a(d + 0.5) - point_a(d - 0.5)).normalized()


# Repère horizontal à la fraction f du circuit : x = droite, y = haut, -z = devant.
func repere(f: float) -> Transform3D:
	var d := f * longueur
	var t := tangente_a(d)
	var devant := Vector3(t.x, 0.0, t.z).normalized()
	var droite := devant.cross(Vector3.UP)
	return Transform3D(Basis(droite, Vector3.UP, -devant), point_a(d))


# Vitesse du wagon : plus lent en haut, plus rapide en bas (comme des montagnes russes).
func vitesse_a(d: float) -> float:
	return clampf(6.0 + (hauteur_moyenne - point_a(d).y) * 0.25, 3.5, 10.0)


func _ready() -> void:
	# Rails : trois courbes décalées de la courbe centrale, transformées en tubes
	var gauche := PackedVector3Array()
	var droite := PackedVector3Array()
	var dessous := PackedVector3Array()
	for i in echant.size():
		var t := (echant[mini(i + 1, echant.size() - 1)] - echant[maxi(i - 1, 0)]).normalized()
		var cote := t.cross(Vector3.UP).normalized()
		gauche.append(echant[i] - cote * 0.75)
		droite.append(echant[i] + cote * 0.75)
		dessous.append(echant[i] - Vector3.UP * 0.45)
	var acier := Structures.matiere(Color(0.85, 0.88, 0.95), 0.0, 0.25)
	acier.metallic = 0.7
	Structures.objet(self, Structures.balayer(gauche, 0.09, 6), acier)
	Structures.objet(self, Structures.balayer(droite, 0.09, 6), acier)
	Structures.objet(self, Structures.balayer(dessous, 0.28, 10), Structures.matiere(Color(0.95, 0.35, 0.3)), Vector3.ZERO, true)

	# Traverses tous les 1,2 m et piliers tous les 9 m (MultiMesh : un seul objet pour des centaines)
	var traverse := BoxMesh.new()
	traverse.size = Vector3(3.5, 0.12, 0.35)
	var pilier := CylinderMesh.new()
	pilier.top_radius = 0.18
	pilier.bottom_radius = 0.3
	pilier.height = 1.0
	_repeter(traverse, 1.125, Structures.matiere(Color(0.3, 0.32, 0.4)), false)
	_repeter(pilier, 9.0, Structures.matiere(Color(0.92, 0.9, 0.85)), true)

	_guirlandes()

	# Polygone de contrôle de la chaîne (visible avec la touche B)
	var poly := LigneCourbe.new(Color(1.0, 0.9, 0.3, 0.6))
	poly.add_to_group("courbes_ctrl")
	add_child(poly)
	poly.tracer(PackedVector3Array(controles))
	var pts := LigneCourbe.new(Color(1.0, 0.9, 0.3), true, 9.0)
	pts.add_to_group("courbes_ctrl")
	add_child(pts)
	pts.tracer(PackedVector3Array(controles))


func _repeter(mesh: Mesh, ecart: float, mat: Material, jusquau_sol: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var nb := int(longueur / ecart)
	mm.instance_count = nb
	for k in nb:
		var d := k * ecart
		var p := point_a(d)
		if jusquau_sol:
			var h := p.y - 0.5
			mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(1.0, h, 1.0)), Vector3(p.x, h * 0.5, p.z)))
		else:
			mm.set_instance_transform(k, Transform3D(Basis.looking_at(tangente_a(d), Vector3.UP), p - Vector3.UP * 0.2))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)


const SHADER_AMPOULE := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec3 c;
void vertex() { c = COLOR.rgb; }
void fragment() { ALBEDO = c * 2.5; }
"""


# Guirlandes : des poteaux de chaque côté du rail, et entre deux poteaux un fil qui pend.
# Le fil est une Bézier quadratique A -> P1 -> B : le milieu de la courbe est à mi-chemin
# entre le milieu de [AB] et P1, donc pour une flèche f on met P1 à 2f sous le milieu.
func _guirlandes() -> void:
	var ecart := 9.0
	var nb := int(longueur / ecart)
	var poteau := CylinderMesh.new()
	poteau.top_radius = 0.05
	poteau.bottom_radius = 0.08
	poteau.height = 3.5
	var boule := SphereMesh.new()
	boule.radius = 0.13
	boule.height = 0.26
	boule.radial_segments = 8
	boule.rings = 4
	var poteaux := MultiMesh.new()
	poteaux.transform_format = MultiMesh.TRANSFORM_3D
	poteaux.mesh = poteau
	poteaux.instance_count = nb * 2
	var ampoules := MultiMesh.new()
	ampoules.transform_format = MultiMesh.TRANSFORM_3D
	ampoules.use_colors = true
	ampoules.mesh = boule
	ampoules.instance_count = nb * 2 * 5
	var couleurs := [Color(1.0, 0.4, 0.5), Color(1.0, 0.8, 0.3), Color(0.4, 0.9, 1.0), Color(0.6, 1.0, 0.5), Color(0.85, 0.55, 1.0)]
	var n_ampoule := 0
	for c in 2:
		var signe := -1.0 if c == 0 else 1.0
		var fil := PackedVector3Array()
		for k in nb + 1:
			var d := k * ecart
			var a := _haut_du_poteau(d, signe)
			var b := _haut_du_poteau(d + ecart, signe)
			var p1 := (a + b) * 0.5 - Vector3.UP * 2.0 * 0.9
			if k < nb:
				poteaux.set_instance_transform(c * nb + k, Transform3D(Basis(), a - Vector3.UP * 1.75))
				for i in 5:
					var t := (i + 0.5) / 5.0
					ampoules.set_instance_transform(n_ampoule, Transform3D(Basis(), Courbes.bezier2(a, p1, b, t) - Vector3.UP * 0.15))
					ampoules.set_instance_color(n_ampoule, couleurs[(k + i) % couleurs.size()])
					n_ampoule += 1
			if k == nb:
				break
			for i in 8:
				fil.append(Courbes.bezier2(a, p1, b, i / 8.0))
		var ligne := LigneCourbe.new(Color(0.15, 0.15, 0.2))
		add_child(ligne)
		ligne.tracer(fil)
	var mp := MultiMeshInstance3D.new()
	mp.multimesh = poteaux
	mp.material_override = Structures.matiere(Color(0.9, 0.85, 0.8))
	add_child(mp)
	var ma := MultiMeshInstance3D.new()
	ma.multimesh = ampoules
	ma.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ma.material_override = Structures.shader(SHADER_AMPOULE)
	add_child(ma)


func _haut_du_poteau(d: float, signe: float) -> Vector3:
	var t := tangente_a(d)
	var cote := Vector3(t.x, 0.0, t.z).normalized().cross(Vector3.UP)
	return point_a(d) + cote * signe * 1.6 + Vector3.UP * 3.3
