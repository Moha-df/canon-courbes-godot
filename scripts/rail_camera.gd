extends Path3D
## Caméra cinématique sur un rail (Curve3D = Bézier cubiques raccordées).
## Le même chemin sert à extruder le rail visible (CSGPolygon3D).

var actif := false
var camera := Camera3D.new()
var _suiveur := PathFollow3D.new()
var _cible_vue := Vector3(0.0, 2.0, -15.0)


func _init(centre: Vector3, rayon: float, nb := 6, hauteur := 7.0, vague := 4.0) -> void:
	_cible_vue = centre + Vector3(0.0, 2.0, 0.0)
	var c := Curve3D.new()
	for i in nb + 1:
		var angle := TAU * i / nb
		var p := centre + Vector3(cos(angle) * rayon, hauteur + vague * sin(2.0 * angle), sin(angle) * rayon)
		# Tangente au cercle ; longueur 4/3 tan(pi / 2n) R pour approcher un arc de cercle
		var tangente := Vector3(-sin(angle), 0.0, cos(angle)) * rayon * 4.0 / 3.0 * tan(PI / (2.0 * nb))
		c.add_point(p, -tangente, tangente)
	curve = c


func _ready() -> void:
	_suiveur.rotation_mode = PathFollow3D.ROTATION_NONE
	add_child(_suiveur)
	_suiveur.add_child(camera)

	var rail := CSGPolygon3D.new()
	rail.polygon = PackedVector2Array([Vector2(-0.35, -1.3), Vector2(0.35, -1.3), Vector2(0.35, -1.1), Vector2(-0.35, -1.1)])
	rail.mode = CSGPolygon3D.MODE_PATH
	rail.path_interval = 2.0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.35, 0.8, 0.6)
	mat.metallic = 0.5
	rail.material = mat
	add_child(rail)
	rail.path_node = rail.get_path_to(self)


func _process(delta: float) -> void:
	if actif:
		_suiveur.progress_ratio = fmod(_suiveur.progress_ratio + delta * 0.025, 1.0)
		camera.look_at(_cible_vue)


func placer(ratio: float) -> void:
	_suiveur.progress_ratio = ratio
	camera.look_at(_cible_vue)
