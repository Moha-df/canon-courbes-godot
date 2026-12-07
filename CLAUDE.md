# Oral Godot : canon et courbes

Dépôt privé `Moha-df/canon-courbes-godot`. Règles communes : `../../CLAUDE.md`. État : `SUIVI.md`.

- Godot 4.7.2 console : `%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe`
- Vérifier les scripts : `<godot> --headless --path . --quit-after 120` (aucune sortie = OK).
- Captures d'écran du jeu : script pilote hors dépôt (`-s capture.gd`, variable `CAPTURES`), copier ensuite dans `presentation/img/`.
- Rendu des diapos : serveur `powershell -File presentation/presenter.ps1 -SansNavigateur` puis script CDP du scratchpad (`cdp.ps1`, temps réel, captures par étape via `aller(n, etape)`). Le PC a les animations Windows coupées : ne jamais remettre de règle `prefers-reduced-motion`.
- Présentation principale : `presentation/vulgarise.html` (flèches, N = notes, F = plein écran). Le code cité doit rester identique à `scripts/`. Après une modif du jeu : réexporter (`--export-release "Web" presentation/jeu/index.html`).
