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
"controle": [
 "Ce bloc contient deux petites fonctions. La première trouve les 3 points de contrôle du tir. Elle a besoin de la durée du vol T, c'est-à-dire du moment où le boulet touche le sol, qu'on calcule juste avant avec une équation du second degré. La seconde fonction donne un point de la courbe.",
 "P0, c'est la bouche du canon. Une Bézier part toujours de son premier point, donc la courbe part bien du canon.",
 "P1 : on imagine qu'il n'y a pas de gravité. Le boulet irait tout droit. P1 est l'endroit où il serait à la moitié du vol, d'où v fois T divisé par 2.",
 "P2 : on va tout droit pendant tout le vol, puis on retire la chute due à la gravité, un demi g T². On tombe exactement sur le point d'impact au sol.",
 "Les 3 points forment un triangle. La courbe part de P0, finit en P2, et P1 l'attire vers le haut. Et ce n'est pas une approximation : sans air, l'accélération est constante, donc la trajectoire est un polynôme de degré 2, et c'est exactement une Bézier de degré 2.",
 "Deuxième fonction. t va de 0, le départ, à 1, l'arrivée. u, c'est 1 moins t.",
 "Le point de la courbe est un mélange des 3 points, avec des poids. Au milieu du vol, les poids valent un quart, un demi, un quart : P1 compte deux fois plus. Les poids font toujours 1 au total.",
 "On fait varier t de 0 à 1 et on obtient toute la trajectoire. Pour les pointillés, le canon calcule 61 points, et il refait ce calcul à chaque image, dès qu'on bouge la souris.",
],
"bspline": [
 "Avec l'air, la simulation nous a donné une dizaine de points. Ce bloc les relie par une courbe lisse. bspline_segment calcule un morceau de courbe, serrer prépare la liste de points.",
 "Un morceau utilise 4 points voisins, a, b, c, d, et un t qui va de 0 à 1, comme pour la Bézier.",
 "On calcule t au carré, t au cube et 1 moins t une seule fois, pour ne pas les recalculer dans la formule.",
 "Comme pour la Bézier, chaque point reçoit un poids. Au début du morceau, b tire le plus fort, a et c un peu, d pas du tout.",
 "Au milieu, b et c tirent autant l'un que l'autre. La somme des poids fait toujours 1.",
 "À la fin, c'est c qui tire le plus. Le morceau suivant, avec b, c, d et le point d'après, commence exactement à cet endroit. C'est pour ça qu'il n'y a pas de cassure entre les morceaux.",
 "Le problème : une B-spline ne passe pas par ses points. Avec la liste brute, la courbe ne partirait pas de la bouche du canon.",
 "La solution, c'est serrer : on répète le premier point 3 fois et le dernier aussi. Le premier morceau est alors A, A, A, B. Les 3 poids sur A font 1, donc la courbe part exactement de A. Pareil à l'arrivée.",
],
}

# (orateur, titre court, bloc de code ou None, paragraphes, questions possibles)
DIAPOS = [
 (M, "Titre", None, ["Bonjour. On présente un petit jeu de tir au canon où l'on voit la trajectoire du boulet avant de tirer. On va montrer comment les courbes du cours la calculent. Le QR code permet de jouer sur téléphone pendant l'oral."], []),
 (M, "Le projet", None, ["On est dans un wagon qui roule sur un rail. On vise avec la souris et on tire sur des cibles. Les pointillés montrent où le boulet va passer. Tout le décor est aussi construit avec des courbes. La question de départ : comment calculer ces pointillés ?"], []),
 (Z, "Comment on a travaillé", None, ["On le dit simplement : le jeu a été écrit en grande partie avec Claude, une IA. On n'a pas relu tout l'habillage, comme les menus ou les sons. Les courbes, on les a lues et comprises, et c'est ce qu'on présente. Les fonctions de courbes sont très courtes, quelques lignes chacune."], []),
 (Z, "Le plan", None, ["Tout l'oral répond à une question : où va le boulet ? J'explique d'abord le cas sans air, avec une courbe de Bézier. Mohamed explique ensuite le cas avec l'air, avec une B-spline. Ce sont les deux seules parties où l'on montre du code. Ensuite, on montre en images comment les mêmes courbes construisent le reste du jeu."], []),
 (Z, "Rappel : la Bézier", None, ["On place quelques points de contrôle. La courbe part du premier, arrive au dernier, et les points du milieu l'attirent comme des aimants, sans qu'elle passe dessus.", "L'animation montre comment on trouve un point : on coupe chaque segment au même pourcentage, puis on recommence, jusqu'à ce qu'il ne reste qu'un point. C'est l'algorithme de de Casteljau, vu en cours."], []),
 (Z, "L'idée", None, ["Voici la phrase à retenir de ma partie : sans air, le vol d'un boulet est exactement une courbe de Bézier à 3 points. Sans air, la seule force est la gravité, qui est constante. La trajectoire est alors un polynôme de degré 2, et une Bézier de degré 2 décrit exactement ce genre de courbe.", "Avec l'air, c'est plus compliqué : ce sera la partie de Mohamed. D'abord, le code du cas sans air."], []),
 (Z, "Code · partie de Mohamed", "controle", None, ["Pourquoi la courbe ne passe-t-elle pas par P1 ? P1 est un point de contrôle : il attire la courbe sans être dessus.", "Comment calcule-t-on T ? On cherche quand la hauteur du boulet vaut 0. C'est une équation du second degré, on garde la racine positive.", "Pourquoi dire que c'est exact ? Sans air l'accélération est constante, donc la trajectoire est de degré 2, comme une Bézier de degré 2."]),
 (Z, "Le tir sans air dans le jeu", None, ["Voici le résultat dans le jeu, vu de côté avec la touche V. Les pointillés sont la Bézier qu'on vient de calculer. Les traits fins relient P0, P1 et P2 : c'est le triangle de contrôle. Quand on bouge la souris, tout est recalculé à chaque image.", "Je passe la parole à Mohamed pour le cas avec l'air."], []),
 (M, "Rappel : la B-spline", None, ["Une B-spline, c'est une chaîne de petits morceaux de courbe collés bout à bout, sans cassure.", "Quand on bouge un point, seuls les morceaux voisins changent, en rose sur l'animation. Le reste ne bouge pas. C'est le contrôle local, vu en cours.", "Contrepartie : la courbe ne passe pas par ses points. On verra comment on règle ça."], []),
 (M, "On simule", None, ["Avec l'air, le boulet est freiné. Sa trajectoire n'est plus une Bézier et il n'y a plus de formule simple.", "Alors on fait avancer le boulet par petits pas de 1/60 de seconde, comme les images d'un film. Toutes les 0,2 secondes, on note sa position. Ce sont les points verts de l'animation. Le boulet va moins loin que sans air, en gris.", "Il reste à relier ces points par une courbe lisse : c'est le rôle de la B-spline, et c'est le code que je vais montrer."], []),
 (M, "Code · partie de Zainab", "bspline", None, ["Pourquoi répéter le point 3 fois et pas 2 ? Avec 3 copies, les 3 poids non nuls au départ portent tous sur A et font 1 : la courbe part exactement de A. Avec 2 copies, le point suivant compterait encore un peu.", "La courbe passe-t-elle par les points simulés ? Non, elle passe tout près, sauf aux deux bouts grâce à serrer.", "Pourquoi une B-spline plutôt qu'une seule Bézier ? Avec une dizaine de points, une seule Bézier serait de degré 10 et chaque point influencerait toute la courbe. La B-spline reste de degré 3 et chaque point ne change que les morceaux voisins."]),
 (M, "Le tir avec l'air dans le jeu", None, ["Dans le jeu, la touche F active l'air. Les pointillés suivent maintenant la B-spline. Le boulet va moins loin et retombe plus raide qu'avec la Bézier.", "Le vrai boulet fait le même calcul, par pas de 1/60 de seconde : il suit exactement les pointillés.", "Je passe la parole à Zainab pour le reste du jeu."], []),
 (Z, "Les mêmes courbes, partout", None, ["À partir d'ici, plus de code : on montre où les mêmes courbes reviennent dans le jeu.", "Le rail est fait de Bézier mises bout à bout, qui passent par 13 points qu'on a choisis. Les cibles tournent sur des boucles de B-spline. Les anneaux dorés sont des cercles faits de 4 Bézier."], []),
 (Z, "Le décor en deux gestes", None, ["Pour transformer une courbe en objet 3D, le jeu utilise deux gestes.", "Faire tourner : on dessine la moitié d'un phare avec une courbe, puis on la fait tourner autour d'un axe, comme un potier. C'est comme ça qu'on obtient les phares, les arbres et les montgolfières.", "Faire glisser : on fait glisser un petit cercle le long d'une courbe et on obtient un tube. Ce sont les arches, la spirale et l'arc-en-ciel."], []),
 (M, "L'herbe et les feux d'artifice", None, ["Même les petits détails réutilisent la courbe du tir. Un brin d'herbe est une Bézier à 3 points : le vent pousse la pointe et le pied reste fixe.", "Chaque étincelle d'un feu d'artifice suit la parabole du boulet, avec le même code que les pointillés du canon.", "Dans le jeu, la touche B montre les points de contrôle de tout le décor."], []),
 (D, "À retenir", None, ["Zainab : un, sans air, un tir est exactement une Bézier à 3 points.", "Mohamed : deux, avec l'air, on simule le vol puis une B-spline relie les points.", "Zainab : trois, le rail, les cibles et tout le décor réutilisent ces mêmes courbes.", "Mohamed : nos limites. Les cibles ne vont pas à vitesse constante, la B-spline passe près des points simulés sans passer dessus, et il n'y a ni vent ni rebond."], []),
 (D, "Démo", None, ["Mohamed joue, Zainab commente. Lancer le parcours et tirer sur quelques cibles. Touche B : les points de contrôle du décor. Touche V : le tir vu de côté avec son triangle. Touche F : on passe à la B-spline avec l'air.", "Zainab : touche C pour la caméra qui tourne autour du décor. Échap rend la souris, flèche droite pour finir."], []),
 (D, "Merci", None, ["Merci de nous avoir écoutés. Est-ce que vous avez des questions ? La personne qui a présenté la partie concernée répond."], []),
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
