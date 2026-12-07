class_name Courbes
## Évaluation des courbes utilisées dans le projet (Bézier quadratique, B-spline cubique uniforme).


# Bézier quadratique : B(t) = (1-t)² P0 + 2t(1-t) P1 + t² P2
static func bezier2(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return u * u * p0 + 2.0 * u * t * p1 + t * t * p2


static func echantillonner_bezier2(ctrl: Array[Vector3], nb: int) -> PackedVector3Array:
	var res := PackedVector3Array()
	for i in nb + 1:
		res.append(bezier2(ctrl[0], ctrl[1], ctrl[2], float(i) / nb))
	return res


# Une parabole de tir est exactement une Bézier quadratique.
# Départ p0, vitesse v, gravité g, durée du vol T :
#   P1 = p0 + v T / 2      P2 = p0 + v T + g T² / 2
static func controle_parabole(p0: Vector3, v: Vector3, g: Vector3, duree: float) -> Array[Vector3]:
	var p1 := p0 + v * duree * 0.5
	var p2 := p0 + v * duree + 0.5 * g * duree * duree
	return [p0, p1, p2]


# Segment de B-spline cubique uniforme (base de Cox-de Boor, noeuds équidistants)
static func bspline_segment(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	var u := 1.0 - t
	return (u * u * u * a
		+ (3.0 * t3 - 6.0 * t2 + 4.0) * b
		+ (-3.0 * t3 + 3.0 * t2 + 3.0 * t + 1.0) * c
		+ t3 * d) / 6.0


static func nb_segments(n: int, fermee: bool) -> int:
	return n if fermee else n - 3


# Point de paramètre s dans [0, nb_segments[ : la partie entière choisit le segment.
static func bspline_point(pts: Array[Vector3], s: float, fermee: bool) -> Vector3:
	var n := pts.size()
	var i := mini(int(floor(s)), nb_segments(n, fermee) - 1)
	var t := s - i
	if fermee:
		return bspline_segment(pts[i % n], pts[(i + 1) % n], pts[(i + 2) % n], pts[(i + 3) % n], t)
	return bspline_segment(pts[i], pts[i + 1], pts[i + 2], pts[i + 3], t)


static func bspline(pts: Array[Vector3], pas: int, fermee := false) -> PackedVector3Array:
	var res := PackedVector3Array()
	var nb := nb_segments(pts.size(), fermee)
	for k in nb * pas + 1:
		res.append(bspline_point(pts, float(k) / pas, fermee))
	return res


# Répète trois fois les extrémités : la B-spline passe alors par le premier et le dernier point.
static func serrer(pts: PackedVector3Array) -> Array[Vector3]:
	var res: Array[Vector3] = [pts[0], pts[0]]
	for p in pts:
		res.append(p)
	res.append(pts[pts.size() - 1])
	res.append(pts[pts.size() - 1])
	return res


# Bézier cubique : B(t) = (1-t)³ P0 + 3t(1-t)² P1 + 3t²(1-t) P2 + t³ P3
static func bezier3(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return u * u * u * p0 + 3.0 * u * u * t * p1 + 3.0 * u * t * t * p2 + t * t * t * p3


static func echantillonner_bezier3(ctrl: Array[Vector3], nb: int) -> PackedVector3Array:
	var res := PackedVector3Array()
	for i in nb + 1:
		res.append(bezier3(ctrl[0], ctrl[1], ctrl[2], ctrl[3], float(i) / nb))
	return res


# Chaîne de Bézier cubiques qui passe par tous les points donnés.
# Entre A = P[i] et B = P[i+1], les deux poignées valent
#   A + (P[i+1] - P[i-1]) / 6     et     B - (P[i+2] - P[i]) / 6
# Les poignées de part et d'autre d'un point sont alignées : la tangente est continue (raccord C1).
# Résultat : 3n + 1 points de contrôle (P0 P1 P2 P3 = premier segment, P3 P4 P5 P6 = deuxième...).
static func chaine_lisse(pts: Array[Vector3], fermee := false) -> Array[Vector3]:
	var n := pts.size()
	var nb := n if fermee else n - 1
	var res: Array[Vector3] = []
	for i in nb:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var avant: Vector3 = pts[(i - 1 + n) % n] if (fermee or i > 0) else a
		var apres: Vector3 = pts[(i + 2) % n] if (fermee or i + 2 < n) else b
		res.append(a)
		res.append(a + (b - avant) / 6.0)
		res.append(b - (apres - a) / 6.0)
	res.append(pts[nb % n])
	return res


# Échantillonne une chaîne de Bézier cubiques (3n + 1 points de contrôle), `pas` points par segment.
static func echantillonner_chaine(ctrl: Array[Vector3], pas: int) -> PackedVector3Array:
	var res := PackedVector3Array()
	var nb := (ctrl.size() - 1) / 3
	for s in nb:
		for k in pas:
			res.append(bezier3(ctrl[3 * s], ctrl[3 * s + 1], ctrl[3 * s + 2], ctrl[3 * s + 3], float(k) / pas))
	res.append(ctrl[ctrl.size() - 1])
	return res


# Cercle de rayon r dans le plan XY, fait de 4 Bézier cubiques (un quart de cercle chacune).
# Poignées tangentes de longueur 4/3 tan(pi/8) r ≈ 0,552 r : l'erreur est invisible à l'oeil.
static func cercle(r: float) -> Array[Vector3]:
	var k := r * 4.0 / 3.0 * tan(PI / 8.0)
	var res: Array[Vector3] = []
	for i in 4:
		var a := PI / 2.0 * i
		var b := a + PI / 2.0
		res.append(Vector3(cos(a), sin(a), 0.0) * r)
		res.append(Vector3(cos(a), sin(a), 0.0) * r + Vector3(-sin(a), cos(a), 0.0) * k)
		res.append(Vector3(cos(b), sin(b), 0.0) * r - Vector3(-sin(b), cos(b), 0.0) * k)
	res.append(res[0])
	return res
