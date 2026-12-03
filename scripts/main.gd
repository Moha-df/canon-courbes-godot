extends Node3D
## Construit la scène : décor, joueur, cibles sur B-splines, caméra sur rail, interface.

const Joueur := preload("res://scripts/joueur.gd")
const Cible := preload("res://scripts/cible_bspline.gd")
const RailCamera := preload("res://scripts/rail_camera.gd")

const SHADER_SOL := """
shader_type spatial;
varying vec3 pos_monde;
void vertex() { pos_monde = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = pos_monde.xz / 2.0;
	vec2 g = abs(fract(c - 0.5) - 0.5) / fwidth(c);
	float ligne = 1.0 - min(min(g.x, g.y), 1.0);
	ALBEDO = mix(vec3(0.13, 0.16, 0.21), vec3(0.32, 0.42, 0.55), ligne);
	ROUGHNESS = 0.9;
}
"""

var joueur := Joueur.new()
var rail := RailCamera.new(Vector3(0.0, 0.0, -18.0), 34.0)
var camera_cote := Camera3D.new()
var score := 0
var _texte := Label.new()


func _ready() -> void:
	_creer_decor()
	joueur.position = Vector3(0.0, 0.0, 12.0)
	add_child(joueur)
	add_child(rail)
	add_child(camera_cote)

	_ajouter_cible([Vector3(-10, 4, -20), Vector3(-4, 8, -26), Vector3(6, 7, -24),
		Vector3(11, 3, -18), Vector3(4, 2, -14), Vector3(-6, 3, -15)], Color(0.92, 0.25, 0.65), 0.35)
	_ajouter_cible([Vector3(-22, 6, -8), Vector3(-30, 12, -16), Vector3(-20, 15, -28),
		Vector3(-12, 9, -22), Vector3(-16, 3, -12)], Color(0.3, 0.9, 0.55), 0.5)
	_ajouter_cible([Vector3(14, 10, -40), Vector3(26, 16, -46), Vector3(34, 9, -34),
		Vector3(24, 5, -26), Vector3(16, 14, -30), Vector3(10, 6, -34)], Color(0.55, 0.5, 1.0), 0.3)

	var interface := CanvasLayer.new()
	add_child(interface)
	_texte.position = Vector2(24, 18)
	_texte.add_theme_font_size_override("font_size", 20)
	_texte.add_theme_color_override("font_outline_color", Color.BLACK)
	_texte.add_theme_constant_override("outline_size", 6)
	interface.add_child(_texte)
	var viseur := Label.new()
	viseur.text = "+"
	viseur.add_theme_font_size_override("font_size", 28)
	viseur.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	interface.add_child(viseur)


func _creer_decor() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var ciel := ProceduralSkyMaterial.new()
	ciel.sky_top_color = Color(0.16, 0.3, 0.58)
	ciel.sky_horizon_color = Color(0.62, 0.72, 0.84)
	ciel.ground_horizon_color = Color(0.62, 0.72, 0.84)
	env.sky = Sky.new()
	env.sky.sky_material = ciel
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.glow_enabled = true
	var monde := WorldEnvironment.new()
	monde.environment = env
	add_child(monde)

	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	soleil.shadow_enabled = true
	add_child(soleil)

	var mat_sol := ShaderMaterial.new()
	mat_sol.shader = Shader.new()
	mat_sol.shader.code = SHADER_SOL
	_ajouter_bloc(Vector3(0, -0.5, -20), Vector3(160, 1, 160), mat_sol)

	var mat_bloc := StandardMaterial3D.new()
	mat_bloc.albedo_color = Color(0.4, 0.48, 0.56)
	for b in [[Vector3(-6, 1, -6), Vector3(2, 2, 2)], [Vector3(8, 1.5, -10), Vector3(3, 3, 3)],
			[Vector3(-14, 2.5, -30), Vector3(4, 5, 4)], [Vector3(18, 2, -16), Vector3(2, 4, 6)],
			[Vector3(2, 3, -48), Vector3(20, 6, 2)]]:
		_ajouter_bloc(b[0], b[1], mat_bloc)


func _ajouter_bloc(centre: Vector3, taille: Vector3, mat: Material) -> void:
	var corps := StaticBody3D.new()
	corps.position = centre
	var forme := CollisionShape3D.new()
	var boite := BoxShape3D.new()
	boite.size = taille
	forme.shape = boite
	corps.add_child(forme)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = taille
	mesh.mesh = cube
	mesh.material_override = mat
	corps.add_child(mesh)
	add_child(corps)


func _ajouter_cible(points: Array[Vector3], couleur: Color, vitesse: float) -> void:
	var c := Cible.new()
	c.controles = points
	c.couleur = couleur
	c.vitesse = vitesse
	c.touchee.connect(func(): score += 1)
	add_child(c)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_C:
		basculer_rail(not rail.actif)
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_V:
		basculer_vue_cote(not camera_cote.current)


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


func _process(_delta: float) -> void:
	var canon := joueur.canon
	if camera_cote.current and canon.controles.size() > 0:
		var debut: Vector3 = canon.controles[0]
		var fin: Vector3 = canon.controles[canon.controles.size() - 1]
		var milieu := (debut + fin) * 0.5 + Vector3.UP * 3.0
		var cote := joueur.global_transform.basis.x
		camera_cote.global_position = milieu + cote * (debut.distance_to(fin) * 0.3 + 4.0) + Vector3.UP * 1.0
		camera_cote.look_at(milieu)
	var mode := "parabole exacte : Bézier quadratique (3 points)" if canon.frottement == 0.0 \
		else "frottement de l'air : B-spline cubique sur la simulation (%d points)" % canon.controles.size()
	_texte.text = "Trajectoire : %s\nVitesse initiale : %d m/s (molette)\nCibles touchées : %d\n\nClic : tirer   F : frottement   C : caméra sur rail   V : vue de côté   Échap : libérer la souris" \
		% [mode, canon.vitesse, score]
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_texte.text += "\n\nCliquez dans le jeu pour prendre la souris"
