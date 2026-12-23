# Skills tierces

Les dossiers `godot-*` de `.claude/skills/` (sauf `godot-4-8`, écrit pour ce projet) viennent de
[MindsMaster/godot-claude-code-skills](https://github.com/MindsMaster/godot-claude-code-skills), commit `e78c7df`
(19 novembre 2026), licence MIT (`LICENSE-godot-claude-code-skills.txt`). Texte en chinois, écrit pour Godot 4.4 à 4.7.2.

Gardées (jeu 3D en GDScript) : builtin-first, gdscript, 3d, shaders-vfx, audio, animation, performance, ui,
resources-data, scene-architecture, headless-testing, input. Écartées : 2d, 2d-in-3d, csharp, multiplayer,
editor-tooling, et scene-authoring (elle demande de poser le contenu dans des `.tscn`, alors que ce jeu génère tout
par le code).

Copiées telles quelles, sans modification. Les règles du projet (CLAUDE.md et la skill `godot-4-8`) passent avant
leurs conseils, et une API se vérifie dans la référence 4.8 (`godot-4-8/scripts/api.py`).

## awesome-gamedev-agent-skills

Dix skills viennent de
[gamedev-skills/awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills), commit
`2edd54a` (21 décembre 2026), licence Apache-2.0 (`LICENSE-awesome-gamedev-agent-skills.txt` et
`NOTICE-awesome-gamedev-agent-skills.txt`). Texte en anglais, skills Godot écrites pour la 4.8.

Gardées : audio-design, camera-systems, game-feel, game-ui-ux, game-visuals, level-design, procedural-gen,
save-systems, roguelike, godot-export. Écartées : performance-optimization, input-systems et shader-programming (utiliser
godot-performance, godot-input et godot-shaders-vfx quand une skill y renvoie), game-docs (la documentation du jeu est
README, PLAN et PROMPT), steam-publish et itch-publish (à reprendre à la sortie du jeu), les autres moteurs et genres, les
skills Godot en double avec celles
ci-dessus, create-game-assets (aucun asset externe dans ce jeu), game-loop (lance et teste le jeu en autonomie, alors que
rien ne se lance sans demande), et le reste (IA d'ennemis, dialogues, physique, prototypes, game jam), sans usage ici.

Seule modification : le dossier `game-visuals/agents` (réglage pour Codex) est retiré. Les règles du projet passent avant.

## Agents : Claude Code Game Studios

Les dix agents de `.claude/agents/` viennent de
[Donchitos/Claude-Code-Game-Studios](https://github.com/Donchitos/Claude-Code-Game-Studios), commit `abc0de7`
(9 novembre 2026), licence MIT (`LICENSE-claude-code-game-studios.txt`).

Gardés : godot-specialist, godot-gdscript-specialist, godot-shader-specialist, game-designer, economy-designer,
technical-artist, art-director, sound-designer, ux-designer, performance-analyst. Le reste du modèle (39 agents,
75 skills, hooks, permissions, CLAUDE.md) est écarté : il impose sa propre organisation de projet.

Modifiés : les règles de ce projet sont ajoutées en tête ; sont retirés le protocole d'accord avant chaque fichier, les
renvois aux dossiers et skills du modèle, la mémoire d'agent, la délégation entre agents et le système de pitié.
