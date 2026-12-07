class_name LigneCourbe
extends MeshInstance3D
## Trace une polyligne (ou des points) en coordonnées monde.

var _im := ImmediateMesh.new()
var _points_seuls := false


func _init(couleur: Color, points_seuls := false, taille_point := 7.0) -> void:
	mesh = _im
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_points_seuls = points_seuls
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = couleur
	if couleur.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if points_seuls:
		mat.use_point_size = true
		mat.point_size = taille_point
	material_override = mat


func tracer(points: PackedVector3Array) -> void:
	_im.clear_surfaces()
	if points.size() < 2:
		return
	_im.surface_begin(Mesh.PRIMITIVE_POINTS if _points_seuls else Mesh.PRIMITIVE_LINE_STRIP)
	for p in points:
		_im.surface_add_vertex(p)
	_im.surface_end()


func colorer(couleur: Color) -> void:
	var mat := material_override as StandardMaterial3D
	mat.albedo_color = couleur
	if couleur.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
