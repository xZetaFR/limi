# Instructions projet
Lire README, docs/PHOTO-SYSTEM-DEMO.md, docs/GATE-02-BRIEF.md, docs/ART-DIRECTION.md, docs/PRODUCTION.md et docs/STATUS.md avant toute action. Le GDD (jeu complet) est historique : la cible est un **système photographique commercialisable** démontré dans la Galerie des tirages.

- **Agents** : Claude exécute dans Studio et Blender via MCP. Vérifier les capacités réellement disponibles ; ne jamais inventer de captures, de tests ni de mesures. Une simulation doit être annoncée comme telle.
- **Direction** : utilisateur + ChatGPT, approbations explicites. Gate 02 autorisée et livrée en branche ; ne pas démarrer Gate 03 sans accord. Travailler en branche, pas de merge dans main ni de publication sans accord. Mettre à jour STATUS après chaque livraison.
- **Produit** : le cœur `src/PhotoSystem` ne dépend d'aucune salle ni d'aucun chemin d'instance. Tout passe par les tags `Photographable`, `PhotoPortalTarget`, `PhotoDestinationArrival` et par la configuration. La démo (`src/PhotoDemo`, `src/LIMIBuild`) fournit le contenu.
- **Assets** : les téléversements Open Cloud créent des assets permanents sur le compte de l'utilisateur. Demander l'accord, n'utiliser que les dossiers approuvés dans les permissions MCP, ne jamais copier de fichiers pour contourner une approbation. Consigner les ids dans `art/roblox_assets.json`.
- **Sources** : préserver les sources Blender, scripts, textures et sons, ainsi que les outils de reconstruction (`tools/studio_mcp.py`, `tools/setup_photo_assets.lua`). Ne pas supposer Rojo installé.
- **Contenu** : aucune ressource tierce sans licence connue. Pas de reproduction de salles de Viewfinder ou Superliminal.
