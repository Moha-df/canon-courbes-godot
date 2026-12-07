class_name Structures
## Fabrique des objets 3D à partir de courbes, avec deux idées seulement :
##   - balayer : on fait glisser un cercle le long d'une courbe -> un tube (rails, arches, spirale, anneaux)
##   - revolution : on fait tourner un profil autour de l'axe vertical -> un objet rond (phares, arbres, ballons)
## Dans les deux cas, la courbe est d'abord échantillonnée en une liste de points.


# Tube de rayon `rayon` (qui peut varier jusqu'à `rayon_fin`) autour d'une suite de points.
static func balayer(chemin: PackedVector3Array, rayon: float, cotes := 8, rayon_fin := -1.0) -> ArrayMesh:
	if rayon_fin < 0.0:
		rayon_fin = rayon
	var n := chemin.size()
	var sommets := PackedVector3Array()
	var normales := PackedVector3Array()
	var normale := Vector3.ZERO
	for i in n:
		# Tangente : direction entre le point d'avant et le point d'après
		var t := (chemin[mini(i + 1, n - 1)] - chemin[maxi(i - 1, 0)]).normalized()
		if i == 0:
			var ref := Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT
			normale = t.cross(ref).normalized()
		else:
			# On garde la normale précédente, juste redressée pour rester perpendiculaire :
			# le tube ne se vrille pas.
			normale = (normale - normale.dot(t) * t).normalized()
		var binormale := t.cross(normale)
		var r := lerpf(rayon, rayon_fin, float(i) / (n - 1))
		for j in cotes + 1:
			var a := TAU * j / cotes
			var dir := normale * cos(a) + binormale * sin(a)
			sommets.append(chemin[i] + dir * r)
			normales.append(dir)
	return _maillage(sommets, normales, n, cotes)


# Profil : x = distance à l'axe, y = hauteur (z ignoré). On le fait tourner autour de l'axe Y.
static func revolution(profil: PackedVector3Array, cotes := 20) -> ArrayMesh:
	var n := profil.size()
	var sommets := PackedVector3Array()
	var normales := PackedVector3Array()
	for i in n:
		var d := profil[mini(i + 1, n - 1)] - profil[maxi(i - 1, 0)]
		var n2 := Vector2(d.y, -d.x).normalized()   # perpendiculaire au profil, vers l'extérieur
		for j in cotes + 1:
			var a := TAU * j / cotes
			var c := cos(a)
			var s := sin(a)
			sommets.append(Vector3(profil[i].x * c, profil[i].y, profil[i].x * s))
			normales.append(Vector3(n2.x * c, n2.y, n2.x * s))
	return _maillage(sommets, normales, n, cotes)


# Grille de (n anneaux) x (cotes + 1) sommets -> triangles
static func _maillage(sommets: PackedVector3Array, normales: PackedVector3Array, n: int, cotes: int) -> ArrayMesh:
	var indices := PackedInt32Array()
	for i in n - 1:
		for j in cotes:
			var a := i * (cotes + 1) + j
			var b := a + cotes + 1
			indices.append(a)
			indices.append(b)
			indices.append(a + 1)
			indices.append(a + 1)
			indices.append(b)
			indices.append(b + 1)
	var tableaux := []
	tableaux.resize(Mesh.ARRAY_MAX)
	tableaux[Mesh.ARRAY_VERTEX] = sommets
	tableaux[Mesh.ARRAY_NORMAL] = normales
	tableaux[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tableaux)
	return m


static func matiere(couleur: Color, lumiere := 0.0, rugosite := 0.55) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = couleur
	mat.roughness = rugosite
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if lumiere > 0.0:
		mat.emission_enabled = true
		mat.emission = couleur
		mat.emission_energy_multiplier = lumiere
	return mat


# Place un maillage dans la scène. `solide` : les boulets rebondissent dessus (collision exacte).
static func objet(parent: Node, mesh: Mesh, mat: Material, pos := Vector3.ZERO, solide := false) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	if not solide:
		mi.position = pos
		parent.add_child(mi)
		return mi
	var corps := StaticBody3D.new()
	corps.position = pos
	corps.add_child(mi)
	var forme := CollisionShape3D.new()
	var tri := mesh.create_trimesh_shape()
	tri.backface_collision = true
	forme.shape = tri
	corps.add_child(forme)
	parent.add_child(corps)
	return corps
