class_name Balistique
## Physique du boulet : gravité + frottement de l'air quadratique.

const G := Vector3(0.0, -9.81, 0.0)


# a = g - k |v| v   (le frottement s'oppose à la vitesse et croît avec son carré)
static func acceleration(vit: Vector3, k: float) -> Vector3:
	return G - k * vit.length() * vit


# Durée du vol sans frottement jusqu'à la hauteur y_sol :
#   y0 + vy t - g t² / 2 = y_sol  ->  racine positive
static func temps_de_vol(p0: Vector3, v: Vector3, y_sol: float) -> float:
	var g := -G.y
	var disc := v.y * v.y + 2.0 * g * (p0.y - y_sol)
	return (v.y + sqrt(maxf(disc, 0.0))) / g


# Simule le vol avec le même pas que le moteur physique (60 Hz)
# et garde un point tous les `garder` pas.
static func simuler(p0: Vector3, v: Vector3, k: float, t_max: float, garder := 6) -> PackedVector3Array:
	var dt := 1.0 / 60.0
	var pts := PackedVector3Array([p0])
	var pos := p0
	var vit := v
	var n := 0
	while n * dt < t_max and pos.y > 0.0:
		var a := acceleration(vit, k)
		pos += vit * dt + 0.5 * a * dt * dt
		vit += a * dt
		n += 1
		if n % garder == 0 or pos.y <= 0.0:
			pts.append(pos)
	return pts
