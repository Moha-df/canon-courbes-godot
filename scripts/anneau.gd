extends Node3D
## Anneau bonus : un cercle fait de 4 Bézier cubiques, transformé en tube.
## Un boulet qui passe au travers double ses points.

var rayon := 2.4
var _mat := Structures.matiere(Color(1.0, 0.8, 0.25), 1.2, 0.3)
var _t := 0.0
var _flash := 0.0


func _ready() -> void:
	add_to_group("anneaux")
	var cercle := Courbes.echantillonner_chaine(Courbes.cercle(rayon), 12)
	Structures.objet(self, Structures.balayer(cercle, 0.2, 10), _mat)
	var x2 := Label3D.new()
	x2.text = "x2"
	x2.font_size = 96
	x2.outline_size = 16
	x2.pixel_size = 0.01
	x2.modulate = Color(1.0, 0.9, 0.4)
	x2.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(x2)
	var ctrl := LigneCourbe.new(Color(1.0, 0.85, 0.3), true, 8.0)
	ctrl.add_to_group("courbes_ctrl")
	add_child(ctrl)
	var monde := PackedVector3Array()
	for p in Courbes.cercle(rayon):
		monde.append(global_transform * p)
	ctrl.tracer(monde)
	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(_flash - delta * 2.0, 0.0)
	_mat.emission_energy_multiplier = 0.8 + 0.4 * sin(_t * 3.0) + _flash * 5.0


# Le segment [a, b] (un pas du boulet) traverse-t-il le disque de l'anneau ?
# On regarde de quel côté du plan sont a et b, puis où le segment coupe le plan.
func traverse(a: Vector3, b: Vector3) -> bool:
	var n := global_transform.basis.z
	var c := global_position
	var da := (a - c).dot(n)
	var db := (b - c).dot(n)
	if da * db > 0.0 or is_equal_approx(da, db):
		return false
	var p := a.lerp(b, da / (da - db))
	if p.distance_to(c) > rayon:
		return false
	_flash = 1.0
	return true
