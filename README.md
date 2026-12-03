# Canon et courbes (Godot 4.7)

Projet de l'oral de Modélisation de scènes numérisées. On tire au canon en vue à la première personne, et la trajectoire du boulet est décrite par des courbes : une Bézier quadratique quand il n'y a que la gravité, une B-spline cubique quand on ajoute le frottement de l'air. La scène montre aussi trois autres usages des courbes dans Godot.

![Vue de côté de la trajectoire](presentation/img/bezier_cote.png)

## Lancer le projet

1. Installer Godot 4.7 (version standard, pas besoin de .NET).
2. Ouvrir Godot, « Importer », choisir `project.godot`, puis F5.

Commandes :

| Touche | Action |
|---|---|
| Souris | viser |
| ZQSD (ou WASD), Espace | se déplacer, sauter |
| Clic gauche | tirer |
| Molette | vitesse initiale (10 à 60 m/s) |
| F | activer ou couper le frottement de l'air |
| V | vue de côté sur la trajectoire |
| C | caméra sur rail |
| Échap | libérer la souris |

## Jouer dans le navigateur et présenter

Le jeu est aussi exporté pour le web dans `presentation/jeu/` (rendu Compatibility, WebGL 2), et la présentation `vulgarise.html` l'intègre sur la diapo « Démo ».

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

**Les trois autres usages :**

1. Les cibles patrouillent sur des B-splines cubiques fermées (les indices des points de contrôle bouclent modulo n).
2. La caméra cinématique roule sur un `Path3D`, dont la `Curve3D` est une suite de Bézier cubiques. Le même chemin sert à extruder le rail visible avec un `CSGPolygon3D`.
3. Le recul du canon suit une `Curve` 1D (courbe d'animation) : une montée brève puis un retour amorti.

## Organisation

```
scripts/
  courbes.gd        Bézier quadratique, B-spline cubique (ouverte et fermée)
  balistique.gd     gravité, frottement, durée du vol, simulation
  canon.gd          aperçu de la trajectoire, tir, recul
  boulet.gd         intégration du mouvement et détection des impacts
  cible_bspline.gd  cible qui suit une B-spline fermée
  rail_camera.gd    caméra sur rail et rail extrudé
  joueur.gd         déplacement FPS
  main.gd           construction de la scène et interface
presentation/       vulgarise.html : le code expliqué ligne par ligne ; index.html : première version
  jeu/              export web du jeu
Presenter.bat       serveur local + ouverture de la présentation
```

Toute la scène est construite par le code dans `main.gd`, ce qui permet de lire le projet sans passer par l'éditeur.
