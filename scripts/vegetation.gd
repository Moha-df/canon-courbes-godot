class_name Vegetation
## Herbe et fleurs.
## Un brin d'herbe = une Bézier quadratique : P0 au sol, P1 au-dessus, P2 la pointe un peu penchée.
## On l'épaissit en ruban qui s'affine vers la pointe, et on le répète des milliers de fois (MultiMesh).
## Le vent : le shader déplace chaque point du brin de h² (h = hauteur relative). C'est comme pousser
## le point de contrôle : la base reste plantée, la pointe bouge le plus.

const SHADER_PLANTE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 base : source_color = vec3(0.12, 0.3, 0.15);
uniform vec3 pointe : source_color = vec3(0.6, 0.85, 0.35);
uniform float hauteur = 1.0;
uniform float teinte_instance = 0.0;
varying float h;
varying vec3 teinte;
void vertex() {
	h = clamp(VERTEX.y / hauteur, 0.0, 1.0);
	teinte = COLOR.rgb;
	vec3 monde = MODEL_MATRIX[3].xyz;
	float vent = sin(TIME * 1.6 + monde.x * 0.12 + monde.z * 0.08) * 0.6
		+ sin(TIME * 3.7 + monde.x * 0.5) * 0.15;
	vec3 pousse = inverse(mat3(MODEL_MATRIX)) * vec3(vent, 0.0, vent * 0.4);
	VERTEX += pousse * h * h * 0.35;
}
void fragment() {
	vec3 c = mix(base, pointe, h) * mix(vec3(1.0), teinte, 0.35);
	ALBEDO = mix(c, teinte, teinte_instance);
	ROUGHNESS = 0.8;
}
"""


# Brin : ruban le long de la Bézier quadratique, de largeur 1 -> 0
static func _brin(courbure: float) -> ArrayMesh:
	var ctrl: Array[Vector3] = [Vector3.ZERO, Vector3(0.0, 0.55, 0.0), Vector3(courbure, 1.0, 0.05)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pas := 5
	for i in pas:
		var t0 := float(i) / pas
		var t1 := float(i + 1) / pas
		var a := Courbes.bezier2(ctrl[0], ctrl[1], ctrl[2], t0)
		var b := Courbes.bezier2(ctrl[0], ctrl[1], ctrl[2], t1)
		var la := 0.07 * (1.0 - t0)
		var lb := 0.07 * (1.0 - t1)
		for p in [a + Vector3(-la, 0, 0), b + Vector3(-lb, 0, 0), a + Vector3(la, 0, 0),
				a + Vector3(la, 0, 0), b + Vector3(-lb, 0, 0), b + Vector3(lb, 0, 0)]:
			st.set_normal(Vector3(0, 0.4, 1).normalized())
			st.add_vertex(p)
	return st.commit()


# Touffe : 5 brins tournés autour du centre
static func _touffe() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var brin := _brin(0.15 + 0.1 * k)
		var tr := Transform3D(Basis(Vector3.UP, TAU * k / 5.0).scaled(Vector3.ONE * (0.75 + 0.1 * k)),
			Vector3(cos(k * 2.0), 0, sin(k * 2.0)) * 0.12)
		st.append_from(brin, 0, tr)
	return st.commit()


static func planter(jeu: Node3D, pc: Parcours, rng: RandomNumberGenerator, nb_touffes := 5000, nb_fleurs := 900) -> void:
	# Herbe : dans une bande autour du rail, là où le joueur regarde
	var herbe := MultiMesh.new()
	herbe.transform_format = MultiMesh.TRANSFORM_3D
	herbe.use_colors = true
	herbe.mesh = _touffe()
	herbe.instance_count = nb_touffes
	for k in nb_touffes:
		var p := _pres_du_rail(pc, rng, 40.0)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.5))
		herbe.set_instance_transform(k, Transform3D(b, p))
		herbe.set_instance_color(k, Color(0.8, 0.95, 0.5).lerp(Color(1.0, 0.75, 0.4), rng.randf() * 0.6))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = herbe
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = Structures.shader(SHADER_PLANTE, {"hauteur": 1.0})
	jeu.add_child(mi)

	# Fleurs : une tige (Bézier quadratique en tube) + une corolle (profil de Bézier en révolution)
	var tige := Structures.balayer(Courbes.echantillonner_bezier2(
		[Vector3.ZERO, Vector3(0.15, 0.4, 0.0), Vector3(0.0, 0.8, 0.0)], 8), 0.025, 4)
	var profil := Courbes.echantillonner_bezier3(
		[Vector3(0.0, 0.78, 0), Vector3(0.28, 0.8, 0), Vector3(0.12, 1.0, 0), Vector3(0.3, 1.12, 0)], 8)
	var corolle := Structures.revolution(profil, 6)   # 6 côtés : on dirait des pétales
	var couleurs := [Color(1.0, 0.35, 0.5), Color(1.0, 0.85, 0.3), Color(0.75, 0.5, 1.0), Color(1.0, 1.0, 1.0), Color(1.0, 0.55, 0.25)]
	var tiges := MultiMesh.new()
	var fleurs := MultiMesh.new()
	for mm in [tiges, fleurs]:
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.instance_count = nb_fleurs
	tiges.mesh = tige
	fleurs.mesh = corolle
	var centre := Vector3.ZERO
	var couleur := Color.WHITE
	for k in nb_fleurs:
		if k % 12 == 0:   # les fleurs poussent en massifs d'une même couleur
			centre = _pres_du_rail(pc, rng, 35.0)
			couleur = couleurs[rng.randi() % couleurs.size()]
		var p := centre + Vector3(rng.randf_range(-3.0, 3.0), 0.0, rng.randf_range(-3.0, 3.0))
		var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4)), p)
		tiges.set_instance_transform(k, tr)
		fleurs.set_instance_transform(k, tr)
		tiges.set_instance_color(k, Color(0.5, 0.8, 0.4))
		fleurs.set_instance_color(k, couleur)
	for paire in [[tiges, 0.0], [fleurs, 1.0]]:
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = paire[0]
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.material_override = Structures.shader(SHADER_PLANTE, {"hauteur": 1.0, "teinte_instance": paire[1]})
		jeu.add_child(inst)


static func _pres_du_rail(pc: Parcours, rng: RandomNumberGenerator, bande: float) -> Vector3:
	var q := pc.echant[rng.randi() % pc.echant.size()]
	var p := Vector3(q.x + rng.randf_range(-bande, bande), 0.0, q.z + rng.randf_range(-bande, bande))
	return p
