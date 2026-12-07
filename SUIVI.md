# Suivi (07/12/2026)

## Fait
- Projet Godot 4.7 : canon FPS, aperçu Bézier quadratique (sans frottement) / B-spline cubique sur simulation (frottement, touche F), boulet intégré avec la même physique + raycast.
- 3 autres usages : cibles sur B-splines fermées, caméra sur rail Curve3D + rail extrudé CSGPolygon3D (C), Curve 1D pour le recul. Vue de côté (V).
- Présentation HTML 14 diapos (index.html, gardée de côté).
- Présentation vulgarisée (vulgarise.html) : 19 diapos, 9 blocs de code déroulés ligne par ligne, encarts « Vu en cours ».
- Relecture complète : bloc 5 ajouté (`_mettre_a_jour_apercu`, la fonction qui assemble tout), lignes jamais expliquées ajoutées (entrées et état initial de `simuler`, `if _arrete`, masque de collision du rayon, `mini` et cas ouvert de `bspline_point`, `Curve3D.new` / `curve = c` / PathFollow3D). Extraits vérifiés identiques aux sources.
- Export web (presentation/jeu/, 39 Mo) intégré sur la diapo Démo ; `Presenter.bat` lance un serveur local PowerShell (port 8642). Flèches ←/→ relayées depuis le jeu vers la présentation.
- Bug corrigé : Windows a les animations désactivées sur ce PC → Chrome signale prefers-reduced-motion → toutes les animations coupées et courbes « dessine » invisibles. Règle reduced-motion retirée (ici et dans `_deck`).

- 07/12 : binôme = Zainab Elamri. Diapos réparties (prénom en bas à droite de chaque diapo, `data-orateur`) : Mohamed 1-2, 6-9, 14-17, 22-23 ; Zainab 3-5, 10-13, 18-21 ; 24-26 à deux. Notes alignées.
- Script de l'oral (technique, une entrée par appui de flèche sur les diapos de code, questions du jury) : `presentation/script.html`, généré par `outils/generer_script.py` (modifier le texte dans ce script puis relancer), servi sur Vercel à `/presentation` (ancienne `index.html` renommée `premiere-version.html` pour libérer la route).
- Fichiers internes (CLAUDE.md, SUIVI.md, captures, PDF du cours) désormais versionnés, à la demande de Mohamed, pour que Zainab voie tout.

## Reste à faire
- Ajouter Zainab comme collaboratrice du dépôt GitHub (Mohamed).
- Tester la démo à la main (Presenter.bat, clic dans le jeu, Échap, flèches) et répéter l'oral.
- Décider si la phrase « assistants LLM » de la diapo 17 reste.

## Pistes si du temps
- Vitesse constante des cibles (reparamétrage par longueur d'arc).
