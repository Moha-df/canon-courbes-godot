extends Node3D
## Construit la scène et fait tourner la partie : menu, décompte, tour de wagon, résultats.

const Joueur := preload("res://scripts/joueur.gd")
const RailCamera := preload("res://scripts/rail_camera.gd")
const FICHIER_RECORD := "user://records.cfg"

const SHADER_SOL := """
shader_type spatial;
varying vec3 pos_monde;
void vertex() { pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = pos_monde.xz / 4.0;
	vec2 g = abs(fract(c - 0.5) - 0.5) / fwidth(c);
	float ligne = 1.0 - min(min(g.x, g.y), 1.0);
	float tache = sin(pos_monde.x * 0.05) * sin(pos_monde.z * 0.043) * 0.5 + 0.5;
	vec3 herbe = mix(vec3(0.24, 0.45, 0.3), vec3(0.34, 0.55, 0.32), tache);
	ALBEDO = mix(herbe, vec3(0.5, 0.68, 0.5), ligne * 0.35);
	ROUGHNESS = 0.95;
}
"""

# Points de passage du circuit : le rail est la chaîne de Bézier lisse qui passe par eux
const PASSAGES: Array[Vector3] = [
	Vector3(0, 4, 15), Vector3(35, 5, 8), Vector3(65, 9, -15), Vector3(80, 17, -50),
	Vector3(66, 24, -88), Vector3(30, 23, -108), Vector3(-5, 11, -104), Vector3(-35, 4, -82),
	Vector3(-65, 5, -60), Vector3(-80, 9, -22), Vector3(-65, 6, 14), Vector3(-38, 4, 30), Vector3(-15, 4, 26)]

enum Etat { TITRE, DECOMPTE, JEU, FIN }

static var lancement := ""   # garde le mode choisi quand on recharge la scène (R pour rejouer)

var parcours := Parcours.new(PASSAGES)
var joueur := Joueur.new()
var rail := RailCamera.new(parcours.centre, 125.0, 8, 42.0, 10.0)
var camera_cote := Camera3D.new()
var sons := Sons.new()
var wagon := Node3D.new()

var etat := Etat.TITRE
var mode := ""
var distance := 0.0
var score := 0
var record := 0
var combo := 0
var meilleur_combo := 0
var tirs := 0
var cibles_detruites := 0
var jauge := 1.0          # réserve de ralenti (clic droit)
var vue_courbes := false  # touche B : montrer tous les polygones de contrôle

var _cibles: Array[Cible] = []
var _decompte := 0.0
var _secousse := 0.0
var _gel := 0.0
var _dernier_ms := 0

var _score_lbl: Label
var _info_lbl: Label
var _combo_lbl: Label
var _message: Label
var _viseur: Label
var _aide: Label
var _progression: ProgressBar
var _ralenti: ProgressBar
var _ecran: ColorRect
var _grand_titre: Label
var _ecran_txt: Label
var _etoiles: Array[Polygon2D] = []


func _ready() -> void:
	Engine.time_scale = 1.0
	add_to_group("jeu")
	add_child(sons)
	_creer_decor()
	add_child(parcours)
	Niveau.construire(self, parcours)
	add_child(rail)
	_creer_wagon()
	add_child(joueur)
	add_child(camera_cote)
	_creer_interface()
	var cfg := ConfigFile.new()
	if cfg.load(FICHIER_RECORD) == OK:
		record = int(cfg.get_value("parcours", "record", 0))
	_appliquer_vue_courbes()
	_placer_sur_rail(0.0, true)
	if lancement == "":
		_titre()
	else:
		demarrer(lancement)


func ajouter_cible(c: Cible) -> void:
	c.touchee.connect(_sur_touchee)
	_cibles.append(c)
	add_child(c)


# --- États de la partie ---------------------------------------------------------------------

func _titre() -> void:
	etat = Etat.TITRE
	rail.actif = true
	rail.camera.make_current()
	joueur.controle = false
	joueur.canon.actif = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ecran.visible = true
	_grand_titre.text = "CANON & COURBES"
	_ecran_txt.text = "Un tour de wagon sur un rail en Bézier : explose un maximum de cibles !\n\n" \
		+ "[Clic] ou [1]   Parcours          [2]   Tir libre\n\n" \
		+ "Record : %d\n\n" % record \
		+ "Souris : viser     Molette : puissance     Clic droit : ralenti\n" \
		+ "Les anneaux dorés doublent les points du boulet qui les traverse.\n" \
		+ "Enchaîne les cibles sans rater : le combo monte jusqu'à x5."
	for e in _etoiles:
		e.visible = false


func demarrer(m: String) -> void:
	lancement = m
	mode = m
	_ecran.visible = false
	rail.actif = false
	joueur.camera.make_current()
	joueur.controle = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if mode == "parcours":
		joueur.sur_rail = true
		distance = 0.0
		_placer_sur_rail(0.0, true)
		joueur.regarder(0.0)
		joueur.canon.actif = false
		etat = Etat.DECOMPTE
		_decompte = 3.0
		_annoncer("3", Color.WHITE)
		sons.jouer("bip")
	else:
		joueur.sur_rail = false
		joueur.global_position = Niveau._sol(parcours.repere(0.0) * Vector3(-4.0, 0.0, 10.0))
		var t := parcours.tangente_a(0.0)
		joueur.cap_rail = 0.0
		joueur.regarder(atan2(-t.x, -t.z))
		for c in _cibles:
			c.reapparait = true
		vue_courbes = true
		_appliquer_vue_courbes()
		joueur.canon.actif = true
		etat = Etat.JEU


func _fin() -> void:
	etat = Etat.FIN
	joueur.canon.actif = false
	joueur.controle = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	rail.actif = true
	rail.placer(0.0)
	rail.camera.make_current()
	sons.jouer("fin")
	var nouveau := score > record
	if nouveau:
		record = score
		var cfg := ConfigFile.new()
		cfg.set_value("parcours", "record", record)
		cfg.save(FICHIER_RECORD)
	var ratio := float(cibles_detruites) / maxf(_cibles.size(), 1.0)
	var nb_etoiles := 0
	for seuil in [0.35, 0.65, 0.9]:
		if ratio >= seuil:
			nb_etoiles += 1
	var precision := 100.0 * cibles_detruites / maxf(tirs, 1.0)
	_ecran.visible = true
	_grand_titre.text = "PARCOURS TERMINÉ"
	_ecran_txt.text = "\n\n\nScore : %d%s\n\n" % [score, "      NOUVEAU RECORD !" if nouveau else "      (record : %d)" % record] \
		+ "Cibles : %d / %d      Précision : %d %%      Meilleur combo : x%d\n\n" % [cibles_detruites, _cibles.size(), int(precision), mini(meilleur_combo, 5)] \
		+ "[R] rejouer      [M] menu"
	for i in _etoiles.size():
		var e := _etoiles[i]
		e.visible = true
		e.color = Color(1.0, 0.82, 0.25) if i < nb_etoiles else Color(1.0, 1.0, 1.0, 0.18)
		e.scale = Vector2.ZERO
		var tw := e.create_tween()
		tw.tween_interval(0.3 + i * 0.25)
		tw.tween_property(e, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if i < nb_etoiles:
			tw.tween_callback(sons.jouer.bind("touche", 1.0 + i * 0.25))


# --- Boucle -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	# Temps réel (indépendant du ralenti) pour l'interface et la jauge
	var maintenant := Time.get_ticks_msec()
	var reel := 0.0 if _dernier_ms == 0 else clampf((maintenant - _dernier_ms) / 1000.0, 0.0, 0.1)
	_dernier_ms = maintenant
	var en_pause := mode == "parcours" and etat != Etat.FIN and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED

	if etat == Etat.DECOMPTE and not en_pause:
		var avant := ceili(_decompte)
		_decompte -= reel
		var apres := ceili(_decompte)
		if apres != avant:
			if apres > 0:
				_annoncer(str(apres), Color.WHITE)
				sons.jouer("bip")
			else:
				_annoncer("GO !", Color(0.5, 1.0, 0.6))
				sons.jouer("go")
				etat = Etat.JEU
				joueur.canon.actif = true
	elif etat == Etat.JEU and mode == "parcours":
		distance += parcours.vitesse_a(distance) * delta
		if distance >= parcours.longueur:
			distance = parcours.longueur
			_fin()
	if mode == "parcours" and etat != Etat.FIN:
		_placer_sur_rail(distance, false, reel)

	_gerer_ralenti(reel, en_pause)
	_secousse = maxf(_secousse - reel * 2.5, 0.0)
	var s := _secousse * _secousse * 0.3
	joueur.camera.h_offset = randf_range(-s, s)
	joueur.camera.v_offset = randf_range(-s, s)
	for n in get_tree().get_nodes_in_group("nuages"):
		(n as Node3D).position.x += reel * 1.5
	_vue_cote()
	_maj_interface(en_pause)


func _placer_sur_rail(d: float, immediat := false, reel := 0.0) -> void:
	var p := parcours.point_a(d)
	var t := parcours.tangente_a(d)
	wagon.global_transform = Transform3D(Basis.looking_at(t, Vector3.UP), p + Vector3.UP * 0.1)
	if joueur.sur_rail:
		joueur.global_position = p + Vector3.UP * 0.55
		var cap := atan2(-t.x, -t.z)
		joueur.cap_rail = cap if immediat else lerp_angle(joueur.cap_rail, cap, minf(reel * 3.0, 1.0))


# Clic droit : le temps ralentit tant qu'il reste de la jauge. Elle se recharge en touchant.
func _gerer_ralenti(reel: float, en_pause: bool) -> void:
	var veut := etat == Etat.JEU and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and jauge > 0.0 and not en_pause
	if veut:
		jauge = maxf(jauge - reel / 4.0, 0.0)
	else:
		jauge = minf(jauge + reel / 25.0, 1.0)
	if en_pause:
		Engine.time_scale = 0.0
	elif _gel > 0.0:
		_gel -= reel
		Engine.time_scale = 0.05      # micro-arrêt au moment de l'impact
	else:
		Engine.time_scale = lerpf(Engine.time_scale, 0.3 if veut else 1.0, minf(reel * 10.0, 1.0))
		if absf(Engine.time_scale - 1.0) < 0.01:
			Engine.time_scale = 1.0


# --- Événements envoyés par le canon et les boulets (groupe "jeu") ------------------------------

func au_tir(_pos: Vector3) -> void:
	tirs += 1
	sons.jouer("tir", randf_range(0.9, 1.1), -3.0)
	_secousse = maxf(_secousse, 0.4)


func boulet_rate(pos: Vector3) -> void:
	sons.jouer("impact", randf_range(0.8, 1.1), _volume(pos))
	if etat != Etat.JEU:
		return
	if combo >= 2:
		Effets.texte(self, pos + Vector3.UP, "combo perdu", Color(0.8, 0.8, 0.9), 0.6)
		sons.jouer("rate")
	combo = 0


func anneau_traverse(anneau: Node3D, bonus: int) -> void:
	sons.jouer("anneau", 0.9 + 0.15 * bonus)
	Effets.texte(self, anneau.global_position + Vector3.UP * 3.0, "x%d" % bonus, Color(1.0, 0.85, 0.3), 1.3)
	Effets.eclat(self, anneau.global_position, Color(1.0, 0.85, 0.3), 30, 6.0)


func _sur_touchee(cible: Node3D, boulet) -> void:
	var c := cible as Cible
	cibles_detruites += 1
	combo += 1
	meilleur_combo = maxi(meilleur_combo, combo)
	var mult := mini(combo, 5)
	var bonus := 1
	var dist := 10.0
	if boulet != null:
		bonus = boulet.bonus
		dist = (boulet.origine as Vector3).distance_to(c.centre())
	# Plus c'est loin, plus ça rapporte ; puis combo et anneaux multiplient
	var gain := (c.points + int(dist * 3.0)) * mult * bonus
	if etat == Etat.JEU or mode == "libre":
		score += gain
	var txt := "+%d" % gain
	if mult > 1 or bonus > 1:
		txt += "  x%d" % (mult * bonus)
	Effets.texte(self, c.centre() + Vector3.UP * 1.5, txt, c.couleur.lightened(0.4), 1.0 + 0.1 * mult)
	if dist > 45.0:
		Effets.texte(self, c.centre() + Vector3.UP * 4.0, "TIR LOINTAIN !", Color(0.6, 1.0, 1.0), 0.8)
	sons.jouer("touche", 1.0 + 0.12 * (mult - 1))
	_secousse = maxf(_secousse, 0.55)
	_gel = 0.05
	jauge = minf(jauge + 0.12, 1.0)
	_pulser(_viseur, 1.8, Color(1.0, 0.4, 0.65))
	_pulser(_score_lbl, 1.25, Color(1.0, 0.95, 0.6))
	if mult > 1:
		_pulser(_combo_lbl, 1.4, Color.WHITE)
	if mode == "parcours" and cibles_detruites == _cibles.size():
		_annoncer("TOUTES LES CIBLES !", Color(1.0, 0.85, 0.3))


func _volume(pos: Vector3) -> float:
	var cam := get_viewport().get_camera_3d()
	return -clampf(cam.global_position.distance_to(pos) * 0.25, 0.0, 18.0)


# --- Commandes ------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if etat == Etat.TITRE:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			demarrer("parcours")
		elif event is InputEventKey and event.pressed:
			match event.physical_keycode:
				KEY_1, KEY_KP_1, KEY_ENTER, KEY_SPACE: demarrer("parcours")
				KEY_2, KEY_KP_2: demarrer("libre")
		return
	if not (event is InputEventKey and event.pressed):
		return
	match event.physical_keycode:
		KEY_R:
			get_tree().reload_current_scene()
		KEY_M:
			lancement = ""
			get_tree().reload_current_scene()
		KEY_B:
			vue_courbes = not vue_courbes
			_appliquer_vue_courbes()
		KEY_C:
			if etat != Etat.FIN:
				basculer_rail(not rail.actif)
		KEY_V:
			if etat != Etat.FIN:
				basculer_vue_cote(not camera_cote.current)


func _appliquer_vue_courbes() -> void:
	for n in get_tree().get_nodes_in_group("courbes_ctrl"):
		(n as Node3D).visible = vue_courbes
	joueur.canon.afficher_controles = vue_courbes


func basculer_rail(actif: bool) -> void:
	rail.actif = actif
	joueur.controle = not actif
	if actif:
		rail.camera.make_current()
	else:
		joueur.camera.make_current()


# Vue de profil : on regarde la trajectoire de côté, le joueur garde la main
func basculer_vue_cote(actif: bool) -> void:
	rail.actif = false
	joueur.controle = true
	if actif:
		camera_cote.make_current()
	else:
		joueur.camera.make_current()


func _vue_cote() -> void:
	var canon := joueur.canon
	if camera_cote.current and canon.controles.size() > 0:
		var debut: Vector3 = canon.controles[0]
		var fin: Vector3 = canon.controles[canon.controles.size() - 1]
		var milieu := (debut + fin) * 0.5 + Vector3.UP * 3.0
		var cote := joueur.global_transform.basis.x
		camera_cote.global_position = milieu + cote * (debut.distance_to(fin) * 0.3 + 4.0) + Vector3.UP * 1.0
		camera_cote.look_at(milieu)


# --- Décor ----------------------------------------------------------------------------------

func _creer_decor() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color(0.2, 0.36, 0.7)
	ciel.sky_horizon_color = Color(0.98, 0.76, 0.6)
	ciel.ground_horizon_color = Color(0.98, 0.76, 0.6)
	ciel.ground_bottom_color = Color(0.3, 0.35, 0.45)
	env.sky = Sky.new()
	env.sky.sky_material = ciel
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.9, 0.75, 0.7)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.0
	var monde := WorldEnvironment.new()
	monde.environment = env
	add_child(monde)

	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-38.0, -40.0, 0.0)
	soleil.light_color = Color(1.0, 0.93, 0.82)
	soleil.shadow_enabled = true
	soleil.directional_shadow_max_distance = 160.0
	add_child(soleil)

	var mat_sol := ShaderMaterial.new()
	mat_sol.shader = Shader.new()
	mat_sol.shader.code = SHADER_SOL
	var corps := StaticBody3D.new()
	corps.position = parcours.centre + Vector3(0.0, -0.5, 0.0)
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = Vector3(700.0, 1.0, 700.0)
	forme.shape = boite
	corps.add_child(forme)
	var sol := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = boite.size
	sol.mesh = cube
	sol.material_override = mat_sol
	corps.add_child(sol)
	add_child(corps)


func _creer_wagon() -> void:
	add_child(wagon)
	var rouge := Structures.matiere(Color(0.95, 0.3, 0.35), 0.15, 0.4)
	var caisse := BoxMesh.new()
	caisse.size = Vector3(1.7, 0.7, 2.4)
	Structures.objet(wagon, caisse, rouge, Vector3(0.0, 0.2, 0.0))
	# Le nez du wagon : un profil de Bézier en révolution, couché vers l'avant
	var nez := Structures.objet(wagon, Structures.revolution(Courbes.echantillonner_bezier3(
		[Vector3(0.75, 0, 0), Vector3(0.8, 0.5, 0), Vector3(0.4, 0.9, 0), Vector3(0, 1.0, 0)], 10), 16),
		Structures.matiere(Color(1.0, 0.85, 0.3), 0.3, 0.3), Vector3(0.0, 0.2, -1.2))
	nez.rotation_degrees.x = -90.0
	nez.scale = Vector3(1.0, 0.8, 0.45)
	var roue := CylinderMesh.new()
	roue.top_radius = 0.25
	roue.bottom_radius = 0.25
	roue.height = 0.15
	var noir := Structures.matiere(Color(0.15, 0.15, 0.2))
	for x in [-0.8, 0.8]:
		for z in [-0.8, 0.8]:
			var r := Structures.objet(wagon, roue, noir, Vector3(x, -0.15, z))
			r.rotation_degrees.z = 90.0


# --- Interface ------------------------------------------------------------------------------

func _etiquette(parent: Node, taille: int, couleur := Color.WHITE) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.12))
	l.add_theme_constant_override("outline_size", maxi(taille / 5, 5))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _centree(l: Label, decalage := 0.0) -> void:
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.offset_top = decalage * 2.0


func _barre(parent: Node, largeur: float, bas: float, couleur: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.anchor_left = 0.5
	b.anchor_right = 0.5
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = -largeur * 0.5
	b.offset_right = largeur * 0.5
	b.offset_top = -bas - 10.0
	b.offset_bottom = -bas
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color(0.0, 0.0, 0.0, 0.4)
	fond.set_corner_radius_all(5)
	var plein := StyleBoxFlat.new()
	plein.bg_color = couleur
	plein.set_corner_radius_all(5)
	b.add_theme_stylebox_override("background", fond)
	b.add_theme_stylebox_override("fill", plein)
	parent.add_child(b)
	return b


func _creer_interface() -> void:
	var couche := CanvasLayer.new()
	add_child(couche)
	var hud := Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche.add_child(hud)

	_score_lbl = _etiquette(hud, 46)
	_score_lbl.position = Vector2(28, 14)
	_info_lbl = _etiquette(hud, 20, Color(1, 1, 1, 0.85))
	_info_lbl.position = Vector2(30, 76)
	_viseur = _etiquette(hud, 34)
	_viseur.text = "+"
	_centree(_viseur)
	_combo_lbl = _etiquette(hud, 38, Color(1.0, 0.85, 0.3))
	_centree(_combo_lbl, 70.0)
	_message = _etiquette(hud, 96)
	_centree(_message, -150.0)
	_aide = _etiquette(hud, 16, Color(1, 1, 1, 0.8))
	_aide.anchor_top = 1.0
	_aide.anchor_bottom = 1.0
	_aide.offset_left = 24.0
	_aide.offset_top = -100.0
	_progression = _barre(hud, 520.0, 22.0, Color(1.0, 0.45, 0.6))
	_ralenti = _barre(hud, 240.0, 42.0, Color(0.45, 0.9, 1.0))

	_ecran = ColorRect.new()
	_ecran.color = Color(0.04, 0.04, 0.12, 0.6)
	_ecran.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ecran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	couche.add_child(_ecran)
	_grand_titre = _etiquette(_ecran, 88, Color(1.0, 0.92, 0.75))
	_centree(_grand_titre, -230.0)
	_ecran_txt = _etiquette(_ecran, 26)
	_centree(_ecran_txt, 40.0)

	# Étoiles de fin : des polygones à 10 sommets (rayons alternés)
	var forme := PackedVector2Array()
	for i in 10:
		var a := -PI / 2.0 + PI / 5.0 * i
		forme.append(Vector2(cos(a), sin(a)) * (46.0 if i % 2 == 0 else 20.0))
	for i in 3:
		var e := Polygon2D.new()
		e.polygon = forme
		e.visible = false
		_ecran.add_child(e)
		_etoiles.append(e)


func _maj_interface(en_pause: bool) -> void:
	var taille := get_viewport().get_visible_rect().size
	for i in _etoiles.size():
		_etoiles[i].position = Vector2(taille.x * 0.5 + (i - 1) * 120.0, taille.y * 0.5 - 120.0)

	var jeu_visible := etat != Etat.TITRE and etat != Etat.FIN
	for c: Control in [_score_lbl, _info_lbl, _viseur, _combo_lbl, _aide, _ralenti]:
		c.visible = jeu_visible
	_progression.visible = jeu_visible and mode == "parcours"
	if not jeu_visible:
		return

	_score_lbl.text = "%d" % score
	var restantes := 0
	for c in _cibles:
		if not c.detruite:
			restantes += 1
	if mode == "parcours":
		_info_lbl.text = "Record %d      Cibles %d / %d" % [record, cibles_detruites, _cibles.size()]
	else:
		_info_lbl.text = "Tir libre      Cibles en jeu : %d" % restantes
	_combo_lbl.text = "COMBO  x%d" % mini(combo, 5) if combo >= 2 else ""
	_progression.value = distance / parcours.longueur
	_ralenti.value = jauge

	var canon := joueur.canon
	var traj := "parabole = Bézier quadratique (3 points de contrôle)" if canon.frottement == 0.0 \
		else "frottement : B-spline cubique sur la simulation (%d points)" % canon.controles.size()
	_aide.text = "Trajectoire : %s      Vitesse initiale : %d m/s (molette)\n" % [traj, canon.vitesse] \
		+ "Clic : tirer   Clic droit : ralenti   F : frottement   B : voir les courbes   V : vue de côté   C : caméra rail   R : rejouer   M : menu"
	if en_pause:
		_message.text = "PAUSE\n<clic pour reprendre>"
		_message.modulate.a = 1.0
	elif _message.text.begins_with("PAUSE"):
		_message.text = ""


func _annoncer(txt: String, couleur: Color) -> void:
	_message.text = txt
	_message.add_theme_color_override("font_color", couleur)
	_message.pivot_offset = _message.size * 0.5
	var tw := _message.create_tween().set_ignore_time_scale()
	tw.tween_property(_message, "modulate:a", 1.0, 0.0)
	tw.tween_property(_message, "scale", Vector2.ONE, 0.25).from(Vector2.ONE * 1.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(_message, "modulate:a", 0.0, 0.3)


func _pulser(c: Control, force: float, couleur: Color) -> void:
	c.pivot_offset = c.size * 0.5
	var tw := c.create_tween().set_parallel().set_ignore_time_scale()
	tw.tween_property(c, "scale", Vector2.ONE, 0.2).from(Vector2.ONE * force)
	tw.tween_property(c, "modulate", Color.WHITE, 0.25).from(couleur)
