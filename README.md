# Canon et courbes (Godot 4.7)

Projet de l'oral de Modélisation de scènes numérisées. On tire au canon en vue à la première personne, et la trajectoire du boulet est décrite par des courbes : une Bézier quadratique quand il n'y a que la gravité, une B-spline cubique quand on ajoute le frottement de l'air. La scène montre aussi trois autres usages des courbes dans Godot.

![Vue de côté de la trajectoire](presentation/img/bezier_cote.png)

## Lancer le projet

1. Installer Godot 4.7 (version standard, pas besoin de .NET).
2. Ouvrir Godot, « Importer », choisir `project.godot`, puis F5.

## Le jeu

**Parcours** (clic ou touche 1 sur l'écran titre) : on est assis dans un wagon qui fait un tour de circuit (environ 1 min 30). Le rail est une chaîne de Bézier cubiques. Il faut détruire un maximum des 36 cibles au canon : lanternes sur des phares, ballons, gongs sous des arches, drones qui patrouillent sur des B-splines. Fin de partie : score, étoiles, précision, record sauvegardé.

- **Combo** : chaque cible touchée sans tir raté entre deux fait monter le multiplicateur (jusqu'à x5).
- **Anneaux dorés** : un boulet qui passe dedans voit ses points doublés (x4 s'il en traverse deux...).
- **Tir lointain** : plus la cible est loin, plus elle rapporte.
- **Ralenti** (clic droit) : le temps ralentit tant que la jauge bleue n'est pas vide ; elle se recharge en touchant.
- L'aperçu de trajectoire s'arrête sur le premier obstacle et devient **rose** quand le tir va toucher une cible.

**Le décor**, lui aussi fait de courbes : herbe agitée par le vent (chaque brin est une Bézier quadratique), fleurs, rivière, fontaine (chaque jet est une parabole), guirlandes lumineuses le long du rail, aurores en rubans, oiseaux et montgolfières sur des B-splines, îles volantes avec cascades, étoiles filantes, feux d'artifice (chaque étincelle est la même Bézier quadratique que le boulet).

**Sur téléphone** : glisser pour viser, toucher pour tirer, boutons pour la puissance et le ralenti. La page `presentation/jouer/` affiche le jeu seul en plein écran (c'est elle que vise le QR code de la présentation).

**Tir libre** (touche 2) : le mode d'origine, à pied, les cibles réapparaissent.

Commandes :

| Touche | Action |
|---|---|
| Souris | viser |
| Clic gauche | tirer |
| Clic droit (maintenu) | ralenti |
| Molette | vitesse initiale (10 à 60 m/s) |
| ZQSD (ou WASD), Espace | se déplacer, sauter (tir libre) |
| F | activer ou couper le frottement de l'air |
| B | montrer tous les polygones de contrôle (rail, arches, phares, spirale, anneaux, cibles) |
| V | vue de côté sur la trajectoire |
| C | caméra sur rail |
| R / M | rejouer / menu |
| Échap | libérer la souris (pause pendant le parcours) |

## Jouer dans le navigateur et présenter

Le jeu est aussi exporté pour le web dans `presentation/jeu/` (export de l'ancienne version : à refaire avec la commande ci-dessous) (rendu Compatibility, WebGL 2), et la présentation `vulgarise.html` l'intègre sur la diapo « Démo ».

Double-cliquer sur `Presenter.bat` : il lance un petit serveur local (`presentation/presenter.ps1`, rien à installer) et ouvre la présentation sur http://localhost:8642. Ouverte directement depuis le fichier, la présentation marche aussi, mais sans le jeu : un export web a besoin d'être servi en HTTP.

Dans la présentation : flèches pour avancer, N pour les notes, F pour le plein écran. Pendant le jeu, les flèches changent toujours de diapo.

Pour refaire l'export (modèles d'export web de Godot 4.7.2 installés) :

```
godot --headless --path . --export-release "Web" presentation/jeu/index.html
```

## Ce que fait le code

**Le tir sans frottement.** Sous gravité seule, la position du boulet est `p(t) = p0 + v t + g t²/2`, un polynôme de degré 2. C'est donc exactement une courbe de Bézier quadratique, avec `P0 = p0`, `P1 = p0 + v T/2` et `P2 = p0 + v T + g T²/2`, où `T` est la durée du vol jusqu'au sol. Trois points suffisent à décrire tout le tir.

**Le tir avec frottement.** On ajoute une force qui freine le boulet : `a = g - k |v| v`. Cette équation n'a pas de solution simple, alors on la simule pas à pas (60 fois par seconde, comme le moteur physique), puis on lisse les positions obtenues avec une B-spline cubique uniforme. Les extrémités sont répétées trois fois pour que la courbe parte bien de la bouche du canon.

Le boulet lui-même avance avec la même physique que l'aperçu. On voit donc à l'écran qu'il suit la courbe prévue.

**Les autres usages des courbes :**

1. Les cibles mobiles patrouillent sur des B-splines cubiques fermées (les indices des points de contrôle bouclent modulo n).
2. **Le rail du wagon** est une chaîne de Bézier cubiques qui passe par 13 points de passage. Entre deux points A = P[i] et B = P[i+1], les poignées valent `A + (P[i+1] - P[i-1]) / 6` et `B - (P[i+2] - P[i]) / 6` : elles sont alignées de part et d'autre de chaque point, donc la tangente est continue. On échantillonne la courbe une fois, on cumule les longueurs, et le wagon avance en mètres (la vitesse dépend de la hauteur, comme des montagnes russes).
3. **Les structures 3D** sont toutes faites avec deux idées :
   - *balayage* : on fait glisser un petit cercle le long d'une courbe échantillonnée, ce qui donne un tube (rails, arches, spirale, arc-en-ciel, anneaux). Le cercle garde l'orientation du point précédent, redressée pour rester perpendiculaire à la tangente, donc le tube ne se vrille pas.
   - *révolution* : on fait tourner un profil de Bézier cubique autour de l'axe vertical (phares, arbres, montagnes, nuages, ballons, lanternes, nez du wagon).
4. Les anneaux bonus sont des cercles faits de 4 Bézier cubiques (poignées de longueur `4/3 tan(π/8) r`). Pour savoir si un boulet passe dedans, on regarde si son déplacement d'une image traverse le plan de l'anneau, et si le point de traversée est à moins d'un rayon du centre.
5. La caméra cinématique (écran titre, fin de partie, touche C) roule sur un `Path3D`, dont la `Curve3D` est une suite de Bézier cubiques. Le même chemin sert à extruder le rail visible avec un `CSGPolygon3D`.
6. Le recul du canon suit une `Curve` 1D (courbe d'animation) : une montée brève puis un retour amorti.

Les bruitages sont aussi générés par le code (sinus et bruit qui s'éteignent), il n'y a aucun fichier son ni texture.

## Organisation

```
scripts/
  courbes.gd        Bézier quadratique et cubique, chaîne lisse, cercle, B-spline cubique
  structures.gd     balayage (tubes) et révolution : des courbes aux objets 3D
  parcours.gd       le rail du wagon (chaîne de Bézier fermée, longueur cumulée)
  niveau.gd         phares, arches, anneaux, drones, ballons, spirale, paysage
  balistique.gd     gravité, frottement, durée du vol, simulation
  canon.gd          aperçu de la trajectoire (coupé au premier obstacle), tir, recul
  boulet.gd         intégration du mouvement, impacts, traversée des anneaux
  cible_bspline.gd  cible (B-spline fermée ou fixe) : anneau, ballon, lanterne
  anneau.gd         anneau bonus x2
  effets.gd         particules et textes flottants
  vegetation.gd     herbe et fleurs (brins en Bézier quadratique, vent dans le shader)
  ciel.gd           aurores, oiseaux, montgolfières, îles volantes, étoiles filantes
  feux.gd           feux d'artifice et gerbes d'étincelles (paraboles)
  sons.gd           bruitages générés
  rail_camera.gd    caméra sur rail et rail extrudé
  joueur.gd         déplacement FPS et place dans le wagon
  main.gd           partie (menu, décompte, score, combo, ralenti, fin) et interface
presentation/       vulgarise.html : la présentation de l'oral (18 diapos, deux blocs de code commentés, le reste en images du jeu) ; premiere-version.html : première version ; script.html : le texte de l'oral (en ligne : /presentation) ; explication.html : le code expliqué en détail avec ateliers (en ligne : /explication)
  jouer/            page plein écran du jeu (QR code de la présentation)
  jeu/              export web du jeu
Presenter.bat       serveur local + ouverture de la présentation
```

Toute la scène est construite par le code dans `main.gd`, ce qui permet de lire le projet sans passer par l'éditeur.
