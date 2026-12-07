# Suivi (07/12/2026)

## Fait
- Projet Godot 4.7 : canon FPS, aperçu Bézier quadratique (sans frottement) / B-spline cubique sur simulation (frottement, touche F), boulet intégré avec la même physique + raycast.
- 3 autres usages : cibles sur B-splines fermées, caméra sur rail Curve3D + rail extrudé CSGPolygon3D (C), Curve 1D pour le recul. Vue de côté (V).
- Présentation HTML 14 diapos (index.html, gardée de côté).
- Présentation vulgarisée (vulgarise.html) : 19 diapos, 9 blocs de code déroulés ligne par ligne, encarts « Vu en cours ».
- Relecture complète : bloc 5 ajouté (`_mettre_a_jour_apercu`, la fonction qui assemble tout), lignes jamais expliquées ajoutées (entrées et état initial de `simuler`, `if _arrete`, masque de collision du rayon, `mini` et cas ouvert de `bspline_point`, `Curve3D.new` / `curve = c` / PathFollow3D). Extraits vérifiés identiques aux sources.
- Export web (presentation/jeu/, 39 Mo) intégré sur la diapo Démo ; `Presenter.bat` lance un serveur local PowerShell (port 8642). Flèches ←/→ relayées depuis le jeu vers la présentation.
- Bug corrigé : Windows a les animations désactivées sur ce PC → Chrome signale prefers-reduced-motion → toutes les animations coupées et courbes « dessine » invisibles. Règle reduced-motion retirée (ici et dans `_deck`).

- 07/12 : binôme = Zainab Elamri. Prénom de l'orateur en bas à droite de chaque diapo (`data-orateur`).
- 07/12, refonte (demande de Mohamed : un seul point technique par personne, le reste vulgarisé) : 18 diapos au lieu de 26. Code montré : `controle` (Mohamed, diapo 7, parabole = Bézier) et `bspline` (Zainab, diapo 11, lissage + serrer). Le reste en images du jeu actuel (`presentation/img/*.jpg`, capturées avec un pilote Godot hors dépôt) : vues de côté sans air / avec air, rail et cibles, révolution (phare), balayage (arches), herbe, feux. Nouvelle animation `intro-simu` (diapo 10). Blocs JS et entrées COURS des 12 autres blocs supprimés.
- Répartition (inversée le 07/12 à la demande de Mohamed, la Bézier est plus simple pour Zainab) : Zainab 3-8, 13-14 (sans air, code `controle`) ; Mohamed 1-2, 9-12, 15 (avec l'air, code `bspline`) ; 16-18 à deux.
- Page `/explication` (`presentation/explication.html`, générée par `outils/generer_explication.py` depuis `outils/explication_modele.html` : le code est recopié de `scripts/`, ne pas éditer la page à la main) : glossaire des variables, code ligne par ligne (survol = surlignage), 5 ateliers interactifs, questions du jury, antisèche.
- Script de l'oral : `presentation/script.html`, généré par `outils/generer_script.py` (textes dans DIRE et DIAPOS, puis relancer), servi sur Vercel à `/presentation` (ancienne `index.html` renommée `premiere-version.html`).
- Fichiers internes (CLAUDE.md, SUIVI.md, captures, PDF du cours) désormais versionnés, à la demande de Mohamed, pour que Zainab voie tout.

## Reste à faire
- Ajouter Zainab comme collaboratrice du dépôt GitHub (Mohamed).
- Tester la démo à la main (Presenter.bat, clic dans le jeu, Échap, flèches) et répéter l'oral.
- Décider si la phrase « assistants LLM » de la diapo 17 reste.

## Pistes si du temps
- Vitesse constante des cibles (reparamétrage par longueur d'arc).
