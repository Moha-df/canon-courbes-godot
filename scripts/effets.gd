class_name Effets
## Petits effets visuels : gerbe de particules, texte flottant.


static func eclat(parent: Node, pos: Vector3, couleur: Color, nb := 30, vitesse := 8.0) -> void:
	var p := CPUParticles3D.new()
	var boule := SphereMesh.new()
	boule.radius = 0.12
	boule.height = 0.24
	boule.radial_segments = 6
	boule.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = couleur.lightened(0.3)
	boule.material = mat
	p.mesh = boule
	p.amount = nb
	p.lifetime = 0.9
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = vitesse * 0.4
	p.initial_velocity_max = vitesse
	p.gravity = Vector3(0.0, -12.0, 0.0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.6
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.get_tree().create_timer(1.5).timeout.connect(p.queue_free)


# Texte qui monte et s'efface, toujours tourné vers la caméra et lisible de loin.
static func texte(parent: Node, pos: Vector3, txt: String, couleur: Color, taille := 1.0) -> void:
	var l := Label3D.new()
	l.text = txt
	l.font_size = 72
	l.outline_size = 14
	l.modulate = couleur
	l.outline_modulate = Color(0.05, 0.05, 0.1)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.004
	parent.add_child(l)
	l.global_position = pos
	var cam := l.get_viewport().get_camera_3d()
	var dist := 10.0 if cam == null else cam.global_position.distance_to(pos)
	var echelle := clampf(dist * 0.12, 1.0, 8.0) * taille
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector3.ONE * echelle, 0.25).from(Vector3.ONE * echelle * 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "global_position", pos + Vector3.UP * echelle * 1.2, 1.2)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.8)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.5).set_delay(0.8)
	tw.chain().tween_callback(l.queue_free)
