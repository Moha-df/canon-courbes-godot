# Régénère presentation/script.html : python outils/generer_script.py presentation/vulgarise.html presentation/script.html
import re, html, sys

src = sys.argv[1]
dst = sys.argv[2]
s = open(src, encoding="utf-8").read()

blocs = {}
for m in re.finditer(r'\n(\w+): \{\s*\n\s*fichier: "([^"]+)",.*?code: `(.*?)`,.*?etapes: \[(.*?)\n  \]', s, re.S):
    code = m.group(3).replace("\\t", "\t").split("\n")
    et = re.findall(r'\{ l: \[([^\]]*)\], titre: "([^"]*)"', m.group(4))
    blocs[m.group(1)] = (m.group(2), code, [([int(x) for x in l.split(",") if x.strip()], t) for l, t in et])

M, Z, D = "m", "z", "d"
NOMS = {M: "Mohamed", Z: "Zainab", D: "Mohamed et Zainab"}

# Texte à dire pour chaque étape des diapos de code (même nombre que dans la présentation).
DIRE = {
"vol": [
 "Premier bloc : avant de tracer la courbe, il faut connaître T, la durée du vol, c'est-à-dire l'instant où le boulet touche le sol. Tout le reste en dépend.",
 "La fonction reçoit p0, la position de la bouche du canon, v, la vitesse initiale en vecteur 3D, et y_sol, la hauteur du sol (0 dans notre jeu).",
 "G est la constante (0 ; −9,81 ; 0). On prend g = −G.y, donc 9,81, pour travailler avec une valeur positive dans la formule.",
 "Seule la hauteur nous intéresse. Elle vaut y(t) = y0 + vy·t − ½·g·t². On cherche t tel que y(t) = y_sol, ce qui donne ½·g·t² − vy·t − (y0 − y_sol) = 0. disc est le discriminant réduit de cette équation : vy² + 2·g·(y0 − y_sol).",
 "Il y a deux racines. L'une est négative (un instant dans le passé), on garde la positive : T = (vy + √disc) / g. Le maxf(disc, 0) protège le cas où le canon est sous le sol : sans lui, la racine d'un nombre négatif donnerait NaN.",
],
"controle": [
 "Deuxième bloc, le cœur du projet. controle_parabole calcule les 3 points de contrôle de la Bézier. bezier2 évalue la courbe pour un paramètre t entre 0 et 1.",
 "P0 est la bouche du canon : une Bézier passe toujours par son premier point, donc la courbe part bien du canon.",
 "P1 = p0 + v·T/2. Pourquoi ? La dérivée d'une Bézier quadratique en 0 vaut 2·(P1 − P0). Notre paramètre t vaut temps / T, donc la dérivée par rapport à t doit valoir v·T. On résout : P1 = P0 + v·T/2. Concrètement, c'est l'endroit où serait le boulet à mi-vol s'il allait tout droit.",
 "P2 = p0 + v·T + ½·g·T² : c'est la position exacte du boulet à l'instant T, l'équation horaire classique. La courbe finit donc pile au point d'impact.",
 "On renvoie les 3 points. On peut vérifier que c'est exact : la dérivée seconde d'une Bézier quadratique vaut 2·(P0 − 2·P1 + P2), ce qui donne ici g·T². En repassant au temps (on divise par T²), on retrouve g. C'est bien l'accélération du boulet : la courbe n'est pas une approximation.",
 "bezier2 : t va de 0 à 1, u = 1 − t. Comme t est proportionnel au temps, prendre des t régulièrement espacés revient à prendre des instants régulièrement espacés.",
 "La formule est celle de Bernstein en degré 2 : u²·P0 + 2·u·t·P1 + t²·P2. Les trois poids sont positifs et leur somme vaut (u + t)² = 1. À t = 0,5, les poids sont ¼, ½, ¼ : P1 compte deux fois plus.",
 "Pour les pointillés, echantillonner_bezier2 appelle bezier2 pour t = 0, 1/60, …, 1, donc 61 points. Le calcul est direct, pas besoin de de Casteljau en degré 2 : la forme de Bernstein est stable ici.",
],
"simu": [
 "Troisième bloc. Avec l'air, l'équation du mouvement n'a plus de solution simple. On intègre donc numériquement : on avance le temps par petits pas et on note les positions.",
 "acceleration renvoie G − k·|v|·v. Le terme de frottement est opposé à la vitesse, et sa norme vaut k·|v|², c'est un frottement quadratique, le modèle classique pour un projectile dans l'air. k règle son intensité (touche F dans le jeu).",
 "Entrées : départ, vitesse, k, une durée maximale t_max pour ne jamais boucler à l'infini, et garder, le nombre de pas entre deux points enregistrés.",
 "dt = 1/60 s, la même valeur que le pas physique de Godot. C'est voulu : l'aperçu et le vrai boulet font exactement les mêmes calculs, donc la courbe affichée est celle que le boulet va suivre.",
 "pts contient les positions gardées et commence par p0. pos et vit sont l'état courant, n le nombre de pas déjà faits.",
 "La boucle tourne tant qu'on n'a pas dépassé t_max et que le boulet est au-dessus du sol. À chaque pas : on calcule a, puis pos += v·dt + ½·a·dt² (un développement de Taylor à l'ordre 2, en supposant a constante pendant le pas), puis v += a·dt.",
 "On garde un point tous les « garder » pas, ainsi que le dernier, celui où le boulet touche le sol. Le canon appelle simuler avec garder = 12 : une position toutes les 0,2 s, donc une dizaine de points au lieu de plusieurs centaines.",
 "Le tir va moins loin que la parabole grise et redescend plus raide, car le frottement freine surtout la vitesse horizontale. Ces positions vont devenir les points de contrôle d'une B-spline.",
],
"bspline": [
 "Quatrième bloc. bspline_segment évalue un morceau de B-spline cubique uniforme. serrer prépare la liste de points pour que la courbe démarre et finisse au bon endroit.",
 "Un morceau dépend de 4 points consécutifs a, b, c, d et d'un paramètre local t entre 0 et 1.",
 "On précalcule t², t³ et u = 1 − t pour ne pas les recalculer dans la formule.",
 "Les quatre poids sont les fonctions de base de la B-spline cubique uniforme : u³/6, (3t³ − 6t² + 4)/6, (−3t³ + 3t² + 3t + 1)/6 et t³/6. À t = 0 ils valent 1/6, 4/6, 1/6 et 0 : le morceau commence près de b, sans passer exactement dessus.",
 "À t = 0,5 : 1/48, 23/48, 23/48, 1/48. Les poids sont toujours positifs et leur somme vaut 1, donc la courbe reste dans l'enveloppe convexe de ses 4 points.",
 "À t = 1 : 0, 1/6, 4/6, 1/6. C'est exactement la valeur de départ du morceau suivant (b, c, d, e). Le raccord est continu, et même de classe C² : la position, la tangente et la courbure se raccordent. C'est le contrôle local du cours : un point n'influence que 4 morceaux.",
 "Le défaut : une B-spline ne passe pas par ses points de contrôle. Avec les positions brutes, la courbe commencerait à côté de la bouche du canon et finirait au-dessus du sol.",
 "serrer répète le premier et le dernier point trois fois. Le premier morceau est alors (A, A, A, B). À t = 0, les poids donnent (1/6 + 4/6 + 1/6)·A = A : la courbe part exactement du canon. Même chose à la fin. Avec n positions on obtient n + 4 points, donc n + 1 morceaux.",
],
"apercu": [
 "Cinquième bloc : la fonction qui assemble les quatre précédents. Elle est appelée à chaque image, donc dès qu'on bouge la souris ou la molette, l'aperçu est recalculé.",
 "p0 est la position globale de la bouche. La direction est −z dans le repère du canon, c'est la convention « devant » de Godot. On la multiplie par la vitesse choisie à la molette pour obtenir le vecteur v.",
 "On appelle temps_de_vol (bloc 1) puis controle_parabole (bloc 2). On le fait dans les deux cas : sans air c'est la vraie courbe, avec l'air elle sert de référence.",
 "Sans frottement (k = 0) : les 3 points suffisent. On échantillonne la Bézier en 61 points et on vide la courbe grise, qui serait confondue avec la vraie.",
 "Avec frottement : on simule au plus 6 s avec garder = 12 (bloc 3).",
 "On serre la liste (bloc 4) pour que la B-spline parte du canon et finisse au sol.",
 "Courbes.bspline parcourt les morceaux (n − 3 pour une courbe ouverte) et calcule 6 points par morceau avec bspline_segment.",
 "On trace aussi la parabole sans air en gris : on compare directement les deux trajectoires.",
 "Enfin, on trace le polygone de contrôle : le triangle P0 P1 P2 sans air, la chaîne des points serrés avec l'air. C'est ce qu'on voit en blanc dans le jeu.",
],
"boulet": [
 "Sixième bloc : le vrai boulet. Il utilise exactement le même calcul que l'aperçu, et en plus il doit détecter les collisions.",
 "_physics_process est appelée par Godot à chaque pas physique, 60 fois par seconde, avec delta = 1/60. Si le boulet a déjà touché quelque chose (_arrete), on ne fait plus rien.",
 "On mémorise la position de départ du pas et on calcule l'accélération avec la même fonction acceleration que la simulation.",
 "Même schéma d'intégration que simuler : arrivee = depart + v·dt + ½·a·dt², puis v += a·dt. Comme le pas est le même, le boulet suit la courbe de l'aperçu. À 60 m/s, il avance d'un mètre par pas.",
 "C'est le piège classique du « tunneling » : une cible de 30 cm peut se trouver entre deux positions, le boulet ne la toucherait jamais. On lance donc un rayon (raycast) de depart à arrivee et on demande au moteur physique ce qu'il croise. Le 1 est le masque de collision : seule la couche 1 est testée, le joueur est sur la couche 2, donc on ne se touche pas soi-même.",
 "Si le rayon touche un objet, intersect_ray renvoie le point exact et l'objet. _toucher place l'impact à ce point, et si c'est une cible le score augmente.",
 "Sinon le chemin est libre : le boulet prend sa nouvelle position et on recommence au pas suivant.",
],
"boucle": [
 "Septième bloc : les cibles tournent sur une B-spline fermée. s est un réel qui augmente avec le temps, bspline_point renvoie la position correspondante.",
 "n est le nombre de points de contrôle. Pour une courbe fermée il y a autant de morceaux que de points, donc s va de 0 à n.",
 "La partie entière de s donne l'indice i du morceau. mini borne i au dernier morceau : pour s = n pile, on reste dans le dernier morceau avec t = 1 au lieu de sortir de la liste.",
 "t = s − i est la partie décimale, la position dans le morceau.",
 "Pour une courbe fermée, le morceau i utilise les points i, i+1, i+2, i+3 modulo n. Les derniers morceaux réutilisent donc les premiers points, ce qui referme la courbe.",
 "Côté jeu, s est remis entre 0 et n avec fmod. Comme les morceaux sont aussi C² au raccord, la cible fait le tour sans à-coup.",
 "Pour une courbe ouverte, pas de modulo : on ne peut pas dépasser le dernier point, donc n points donnent n − 3 morceaux. C'est le cas de la trajectoire du canon.",
],
"rail": [
 "Huitième bloc : le chemin de la caméra. On crée une Curve3D, que Godot interpole en Bézier cubiques entre les points, chaque point ayant une poignée d'entrée et une de sortie.",
 "nb = 6 points répartis tous les 2π/6 sur un cercle. On boucle jusqu'à nb inclus : le dernier point est le même que le premier, ce qui ferme le tour.",
 "x = cos(angle)·R et z = sin(angle)·R placent le point sur le cercle. La hauteur 7 + 4·sin(2·angle) fait monter et descendre la caméra deux fois par tour.",
 "Les poignées suivent la tangente au cercle (−sin, 0, cos). Leur longueur vient d'un résultat classique : une Bézier cubique approche un arc d'angle θ quand ses poignées mesurent 4/3·tan(θ/4)·R. Ici θ = 2π/6, donc θ/4 = π/12 = 15°, et h = 4/3·tan(15°)·34 ≈ 12,1 m.",
 "add_point prend la position et les deux poignées, en coordonnées relatives : −tangente pour l'entrée, +tangente pour la sortie. Elles sont opposées et de même longueur, donc la tangente est continue en chaque point.",
 "On affecte la courbe au Path3D. Un PathFollow3D glisse dessus via progress_ratio, la caméra est son enfant et vise le centre. Le même chemin est extrudé par un CSGPolygon3D pour dessiner le rail vert.",
],
"recul": [
 "Neuvième bloc : une Curve de Godot. Ce n'est pas un chemin dans l'espace mais une fonction y = f(x) définie par des points, ici le recul du canon en fonction du temps normalisé.",
 "3 points : (0 ; 0) au repos, (0,1 ; 1) recul maximum très tôt, (1 ; 0) retour. Godot interpole entre les points par des cubiques d'Hermite avec des tangentes, donc la courbe est lisse.",
 "Le tir remet _t_recul à 0. À chaque image on ajoute delta / 0,35 : le recul complet dure 0,35 s. minf bloque la valeur à 1 une fois l'animation terminée.",
 "sample(t) lit la courbe. On multiplie par 0,3 : la valeur entre 0 et 1 devient un déplacement entre 0 et 30 cm le long de l'axe z du tube.",
 "À t = 0,1 on est au maximum, le tube est reculé de 30 cm.",
 "Après, le tube revient doucement. L'intérêt : on règle la sensation du tir en déplaçant 3 points, sans toucher au code.",
],
"chaine": [
 "Dixième bloc, la version finale du jeu. On veut un rail qui passe par des points qu'on choisit. Une B-spline ne passe pas par ses points, alors on fait une chaîne de Bézier cubiques, et cette fonction calcule les poignées.",
 "n points. Fermé : n segments (le dernier revient au premier). Ouvert : n − 1. Le résultat res est la liste à plat des points de contrôle : a, poignée, poignée, puis le a suivant, et ainsi de suite.",
 "Pour le segment de a à b, on regarde aussi le point d'avant et le point d'après. En courbe ouverte, aux extrémités, on prend a ou b lui-même faute de voisin.",
 "Poignée de sortie de a : a + (b − avant)/6. C'est la tangente de Catmull-Rom, (b − avant)/2, divisée par 3 comme pour toute conversion vers une Bézier cubique.",
 "Poignée d'entrée de b : b − (après − a)/6. Même formule, vue de l'autre côté.",
 "a, ses deux poignées et b forment les 4 points de contrôle d'une Bézier cubique. Une Bézier passe par son premier et son dernier point, donc le rail passe bien par tous les points choisis.",
 "En un point donné, la poignée d'entrée et la poignée de sortie valent ± (suivant − précédent)/6 : alignées et de même longueur. La tangente est continue (C1), le wagon ne sent pas de cassure. On ajoute le dernier point à la fin pour fermer la liste.",
],
"revolution": [
 "Onzième bloc, le premier geste pour fabriquer du 3D : la surface de révolution. On donne un profil en 2D et on le fait tourner autour de l'axe vertical.",
 "Le profil est une Bézier cubique déjà échantillonnée. Pour chaque point : x est la distance à l'axe, y la hauteur.",
 "Pour l'éclairage il faut une normale. d est la tangente du profil (différence entre le point suivant et le précédent). On la tourne d'un quart de tour, (d.y ; −d.x), ce qui donne la normale 2D, perpendiculaire au profil.",
 "On tourne chaque point du profil de cotes + 1 angles réguliers. À l'angle a, le point (x ; y) devient (x·cos a ; y ; x·sin a) : un cercle de rayon x à la hauteur y. La normale tourne de la même façon. On fait un point de plus que de côtés pour doubler la couture, utile pour les coordonnées de texture.",
 "_maillage relie chaque cercle au suivant : deux triangles par quadrilatère. Les sommets et les normales sont envoyés à Godot sous forme d'ArrayMesh.",
 "La même fonction fabrique les phares, les arbres, les ballons, les montgolfières, les nuages : seuls les points du profil changent.",
],
"balayer": [
 "Douzième bloc, le second geste : le balayage. On fait glisser un cercle le long d'une courbe pour obtenir un tube.",
 "La tangente en chaque point est la différence centrée, point suivant moins point précédent, normalisée.",
 "Le cercle doit être dans le plan perpendiculaire à la tangente, donc il faut une normale. Au premier point, on fait le produit vectoriel de la tangente avec un vecteur de référence : la verticale, ou l'axe x si la tangente est presque verticale (sinon le produit serait presque nul).",
 "Aux points suivants, on ne recalcule pas une normale au hasard : on reprend la précédente et on retire sa composante le long de la nouvelle tangente (une projection de Gram-Schmidt), puis on normalise. Le repère tourne le moins possible d'un point à l'autre, donc le tube ne se vrille pas. C'est une approximation du repère à rotation minimale, alors que le repère de Frenet peut se retourner brusquement. La binormale est t × normale.",
 "Le cercle est le centre plus r·(normale·cos a + binormale·sin a). La normale du sommet est simplement cette direction.",
 "Le rayon est interpolé linéairement de rayon à rayon_fin le long du chemin. Par défaut les deux sont égaux. C'est ce qui affine les arches vers le haut.",
 "On réutilise le même _maillage que pour la révolution : dans les deux cas, on a une grille de cercles à relier.",
],
"feux": [
 "Treizième bloc. Une gerbe de feu d'artifice, c'est 70 étincelles lancées du même point avec des vitesses différentes. Chacune est un boulet sans frottement, donc une parabole.",
 "On ne dessine pas toute la trajectoire, seulement une traînée : la partie entre t0 = âge − 0,35 s et t1 = âge. alpha diminue avec l'âge, donc la gerbe s'éteint.",
 "Pour connaître le morceau de parabole entre t0 et t1, on calcule l'état à t0 avec les équations horaires : position p0 = départ + v·t0 + ½·G·t0², vitesse v0 = v + G·t0.",
 "Ensuite on réutilise controle_parabole, la fonction du bloc 2, avec la durée t1 − t0. Elle donne les 3 points de contrôle exacts du morceau. Aucune nouvelle formule.",
 "On évalue la Bézier en 4 points et on trace 4 segments. L'opacité va de 0 à l'arrière jusqu'à alpha à l'avant, ce qui donne l'effet de traînée.",
],
"herbe": [
 "Quatorzième bloc. Un brin d'herbe est une Bézier quadratique, comme la trajectoire du boulet. Le jeu en place 5 000 touffes de 5 brins.",
 "Les 3 points : le pied à l'origine, P1 juste au-dessus en (0 ; 0,55 ; 0), donc le brin part vertical, et la pointe P2 décalée de « courbure » sur le côté. La tangente au pied est P1 − P0, verticale.",
 "On évalue la courbe en t = 0 ; 0,2 ; … ; 1 et on traite chaque paire de points consécutifs comme un morceau.",
 "Chaque morceau devient un quadrilatère dont la largeur vaut 0,07·(1 − t) : 7 cm au pied, 0 à la pointe. Le brin est un ruban pointu.",
 "Le vent est calculé dans le shader, par la carte graphique, pour chaque sommet. h est la hauteur normalisée du sommet et on le déplace de pousse·h². Pourquoi h² ? Dans une Bézier quadratique, déplacer P2 d'un vecteur δ déplace le point de paramètre t de t²·δ. Le shader imite donc un vent qui pousserait le point P2. Le sinus dépend de la position dans le monde, donc une vague traverse la prairie.",
],
}

# Diapos dans l'ordre de la présentation : (orateur, titre, code ou None, texte, questions)
DIAPOS = [
 (M, "Titre", None, ["Bonjour. Notre sujet : comment un jeu peut afficher à l'avance la trajectoire d'un boulet de canon, avec les courbes du cours, Bézier et B-spline. On va montrer le code réel du jeu, ligne par ligne. Le QR code ouvre le jeu sur téléphone si vous voulez essayer."], []),
 (M, "Le projet", None, ["Le jeu : on est dans un wagon qui roule sur un rail, on vise à la souris et on tire sur des cibles. Les pointillés montrent la trajectoire avant le tir. Le décor est aussi construit à partir de courbes. On commence par la question centrale : comment calculer ces pointillés en temps réel."], []),
 (Z, "Comment on a travaillé", None, ["Le jeu a été écrit en grande partie avec Claude, une IA. On ne prétend pas avoir relu l'habillage : menus, sons, version téléphone. Tout ce qui concerne les courbes, en revanche, on l'a lu et compris, et c'est ce qu'on présente. Les fonctions de courbes sont volontairement courtes, quelques lignes chacune."], []),
 (Z, "Rappel : la Bézier", None, ["Une courbe de Bézier de degré n est définie par n + 1 points de contrôle : P(t) = Σ Bᵢⁿ(t)·Pᵢ pour t entre 0 et 1, où les Bᵢⁿ sont les polynômes de Bernstein. Les poids sont positifs et de somme 1, donc la courbe reste dans l'enveloppe convexe des points.", "Elle passe par le premier et le dernier point, et elle y est tangente au polygone de contrôle. Les points intermédiaires l'attirent sans qu'elle passe dessus.", "L'animation montre de Casteljau : on coupe chaque segment au même rapport t, puis on recommence sur les nouveaux points, jusqu'à n'en avoir plus qu'un. C'est le point P(t). L'algorithme est stable numériquement parce qu'il ne fait que des interpolations linéaires."], ["Pourquoi une Bézier est-elle dite globale ? Chaque polynôme de Bernstein est non nul sur tout ]0, 1[ : bouger un point modifie toute la courbe."]),
 (Z, "Rappel : la B-spline", None, ["Une B-spline est une suite de morceaux polynomiaux raccordés. Chez nous, ce sont des cubiques uniformes : chaque morceau dépend de 4 points consécutifs.", "Les fonctions de base ont un support compact : un point n'influence que 4 morceaux. C'est le contrôle local, en rose sur l'animation. Les raccords sont C², donc pas de cassure ni de saut de courbure.", "Contrepartie : la courbe ne passe pas par ses points de contrôle. On verra dans le code comment forcer le passage aux extrémités."], ["Quelle différence avec une Bézier ? Le degré d'une B-spline ne dépend pas du nombre de points : on peut en ajouter sans augmenter le degré."]),
 (M, "L'idée du projet", None, ["L'idée clé : sans frottement, un boulet a une accélération constante, g. Sa position est donc un polynôme de degré 2 en temps. Or tout polynôme de degré 2 s'écrit exactement comme une Bézier de degré 2. La trajectoire est donc exactement une Bézier à 3 points, pas une approximation.", "Avec le frottement de l'air, l'équation n'a plus de solution simple. On simule le vol pas à pas, puis on lisse les positions obtenues avec une B-spline. On va voir le code de ces deux cas."], []),
 (M, "Code 1", "vol", None, ["Pourquoi pas une recherche numérique de la racine ? L'équation est du second degré, la formule exacte est plus simple et plus rapide."]),
 (M, "Code 2", "controle", None, ["Pourquoi la courbe ne passe-t-elle pas par P1 ? P1 est un point de contrôle, il attire la courbe. Le point à t = 0,5 est au milieu entre P1 et le milieu de [P0, P2].", "Est-ce que ça marche si on tire vers le bas ? Oui, la formule de T reste valable tant que disc ≥ 0."]),
 (M, "Code 3", "simu", None, ["Pourquoi pas la méthode d'Euler simple ? On ajoute le terme ½·a·dt² sur la position, plus précis. Surtout, c'est le même schéma que le boulet : l'aperçu correspond au tir réel.", "Pourquoi garder un point sur 12 ? Avec dt = 1/60, un vol de 3 s ferait 180 points. Une dizaine suffit pour une B-spline lisse."]),
 (Z, "Code 4", "bspline", None, ["Pourquoi tripler et pas doubler ? Avec 3 copies de A, les 3 premiers poids non nuls à t = 0 portent sur A, leur somme vaut 1, donc le point est exactement A. Avec 2 copies il resterait 1/6 du point suivant.", "La B-spline passe-t-elle par les points de la simulation ? Non, elle les approche (sauf aux extrémités grâce à serrer). L'écart est très faible car les points sont serrés."]),
 (Z, "Code 5", "apercu", None, ["Est-ce coûteux de recalculer à chaque image ? Non : une simulation de quelques centaines de pas et 61 évaluations de Bézier, c'est négligeable."]),
 (Z, "Dans le jeu : vue de côté", None, ["À gauche, sans air : on voit la Bézier et son triangle de contrôle P0, P1, P2. Le segment P0P1 est tangent au départ, P1P2 à l'arrivée, ce qui illustre la propriété de tangence aux extrémités.", "À droite, avec l'air : la B-spline et ses points de contrôle serrés. La parabole grise montre que le tir va moins loin et retombe plus raide."], []),
 (Z, "Code 6", "boulet", None, ["Le boulet suit-il exactement l'aperçu ? Oui, même accélération, même pas de temps, même schéma. La seule différence est que l'aperçu en B-spline lisse les positions."]),
 (M, "Trois autres usages", None, ["Les courbes servent à trois autres choses dans la première version du jeu. Les cibles suivent une B-spline fermée. La caméra de cinéma suit un chemin en Bézier cubiques. Et le recul du canon utilise une courbe 1D : elle ne décrit pas un chemin dans l'espace, mais une valeur en fonction du temps."], []),
 (M, "Code 7", "boucle", None, ["La cible va-t-elle à vitesse constante ? Non : s avance régulièrement, mais la longueur des morceaux varie. Il faudrait reparamétrer par la longueur d'arc, c'est une limite qu'on cite."]),
 (M, "Code 8", "rail", None, ["D'où vient 4/3·tan(θ/4) ? On impose que la Bézier passe par le milieu de l'arc : on obtient cette longueur de poignée. L'erreur radiale est de l'ordre de 0,03 % pour un quart de cercle, encore moins pour 60°."]),
 (M, "Code 9", "recul", None, []),
 (Z, "Tout le décor est fait de courbes", None, ["Dans la version finale, tout le décor vient des mêmes outils. Trois fonctions de courbes : la Bézier quadratique, la B-spline, et la chaîne de Bézier cubiques qui passe par des points. Deux gestes pour passer en 3D : la révolution d'un profil et le balayage d'un cercle le long d'une courbe. La touche B montre tous les points de contrôle dans le jeu."], []),
 (Z, "Code 10", "chaine", None, ["Pourquoi pas une B-spline pour le rail ? On veut que le rail passe exactement par les points choisis (par exemple les stations). La chaîne de Bézier interpole, la B-spline approche.", "Quelle continuité ? C1 : la tangente est continue, mais pas forcément la courbure, contrairement à la B-spline qui est C²."]),
 (Z, "Code 11", "revolution", None, []),
 (Z, "Code 12", "balayer", None, ["Pourquoi pas le repère de Frenet ? Il dépend de la courbure : il n'est pas défini sur une ligne droite et il peut se retourner à un point d'inflexion. Le repère transporté évite ces sauts."]),
 (M, "Code 13", "feux", None, []),
 (M, "Code 14", "herbe", None, ["Pourquoi le vent est-il dans le shader ? 25 000 brins mis à jour à chaque image en GDScript seraient trop lents. La carte graphique traite tous les sommets en parallèle."]),
 (D, "À retenir", None, ["Mohamed, idée 1 : sans air, la parabole est exactement une Bézier de degré 2, P1 = P0 + v·T/2 et P2 la position à l'impact.", "Mohamed, idée 2 : quand il n'y a pas de formule, on simule par pas de 1/60 s et on lisse avec une B-spline cubique, en triplant les extrémités.", "Zainab, idée 3 : l'aperçu, le boulet, la fontaine et les feux d'artifice partagent le même calcul, donc ce qu'on voit est ce qui se passe.", "Zainab, idée 4 : une courbe devient un objet 3D par révolution ou par balayage avec un repère transporté.", "Zainab, les limites : pas de vitesse constante sur les B-splines (pas de reparamétrage par longueur d'arc), la B-spline approche les points de la simulation, pas de vent sur le boulet ni de rebond."], []),
 (D, "Démo", None, ["Mohamed joue : lancer le parcours, tirer sur quelques cibles, passer un boulet dans un anneau doré. B pour afficher les points de contrôle. Tir sans air, puis V pour la vue de côté et le triangle de la Bézier. Puis F : la courbe devient une B-spline, la parabole grise reste.", "Zainab commente chaque touche, puis C pour la caméra sur rail. Échap rend la souris, flèche droite pour finir."], []),
 (D, "Merci", None, ["Merci. Est-ce que vous avez des questions ? Celui ou celle qui a présenté la partie concernée répond."], []),
]

def ligne_code(code, nums):
    return "\n".join(html.escape(code[n - 1].replace("\t", "    ")) for n in nums)

TITRES = []
for sec in s.split('<section data-orateur')[1:]:
    t = re.search(r'<(h[12]|p class="grand")[^>]*>(.*?)</(h[12]|p)>', sec, re.S).group(2)
    TITRES.append(re.sub(r'<[^>]+>', ' ', t).replace('  ', ' ').strip())
assert len(TITRES) == len(DIAPOS)

out = []
for i, (qui, titre, bloc, texte, questions) in enumerate(DIAPOS, 1):
    corps = ""
    if bloc:
        fichier, code, etapes = blocs[bloc]
        dire = DIRE[bloc]
        assert len(dire) == len(etapes), (bloc, len(dire), len(etapes))
        titre = f"{titre} · {html.escape(fichier)}"
        corps += f'<details class="tout-code"><summary>Voir tout le bloc</summary><pre>{ligne_code(code, range(1, len(code) + 1))}</pre></details>'
        for k, ((nums, t), d) in enumerate(zip(etapes, dire), 1):
            lignes = f"lignes {nums[0]}-{nums[-1]}" if len(nums) > 1 else (f"ligne {nums[0]}" if nums else "vue d'ensemble")
            pre = f"<pre>{ligne_code(code, nums)}</pre>" if nums else ""
            corps += f'<div class="etape"><div class="et-tete"><span>→ {k}</span><b>{html.escape(t)}</b><em>{lignes}</em></div>{pre}<p>{html.escape(d)}</p></div>'
    else:
        corps += "".join(f"<p>{html.escape(p)}</p>" for p in texte)
    if questions:
        corps += '<div class="questions"><span>Si le jury demande</span>' + "".join(f"<p>{html.escape(q)}</p>" for q in questions) + "</div>"
    out.append(f'<section class="diapo {qui}"><div class="tete"><span>{i} · {html.escape(titre) if not bloc else titre}</span><span class="qui">{NOMS[qui]}</span></div><h2>{html.escape(TITRES[i - 1])}</h2>{corps}</section>')

page = open(dst, encoding="utf-8").read()
debut = page.index("<!-- DIAPOS -->") + len("<!-- DIAPOS -->")
fin = page.index("<!-- /DIAPOS -->")
page = page[:debut] + "\n" + "\n".join(out) + "\n" + page[fin:]
open(dst, "w", encoding="utf-8", newline="").write(page)
print("ok", len(out))
