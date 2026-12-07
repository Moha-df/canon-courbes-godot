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
	traverse.size = Vector3(1.9, 0.12, 0.35)
	var pilier := CylinderMesh.new()
	pilier.top_radius = 0.18
	pilier.bottom_radius = 0.3
	pilier.height = 1.0
	_repeter(traverse, 1.2, Structures.matiere(Color(0.3, 0.32, 0.4)), false)
	_repeter(pilier, 9.0, Structures.matiere(Color(0.92, 0.9, 0.85)), true)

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
