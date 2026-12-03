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
