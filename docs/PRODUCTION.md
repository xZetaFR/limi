# Production — méthode rapide
Principe : bâtir une fois les outils et la DA, puis assembler les salles. Pas cinq heures de modélisation répétitive par salle ; le temps réel sera mesuré après le premier kit. Pas de promesse arbitraire.
 
| Gate | Livrable | Validation |
|---|---|---|
| 00 | GDD, références originales, REF-01 | direction valide image et cohérence |
| 01 | kit architecture minimal + reproduction de REF-01 dans Studio | captures comparatives FPS, lumière, matériaux, proportions |
| 02 | spike photo dans une copie de la salle, T1–T3 | vidéo capture/pose/traversée, mesures, limites |
| 03 | démo 00–02 reliées | test sans aide, reset, cohérence, performance |
| 04 | production en lots de 2–3 salles via kit et règles validés | review groupée, aucune régression |
| 05 | parcours fini, mobile si retenu, QA, optimisation | test du début à la fin et publication décidée par direction |
 
Kit v1 cible ~15 modules : mur, mur ouverture, pilier, arche, dalle, bande carrelage, angle, plafond, baie, porte, encadrement, marche, rampe, garde-corps, passerelle. Primitives Studio en priorité ; Blender pour formes répétées/arrondies et appareil. Matériaux réutilisables avec sources/licences documentées. Générateurs paramétriques déterministes, pivots cohérents, collisions simples, échelle vérifiée. Éviter de créer un mesh par mur ou un matériau par salle.
 
Une room spec tient sur une page : intention, entrée/sortie, obstacle, règle, solution, réemploi, transition, reset et preuve. Une salle normale n'exige pas un gate séparé. Contrôle par lot ; arrêt immédiat uniquement si DA, mécanique ou stabilité régressent. Ne jamais modifier une référence approuvée sans accord. Proposer les variantes dans une branche, garder main stable. Commit, captures, journal court et rapport Claude.
 
## Rapport standard
Branche/commit, modifications, captures comparatives avec même caméra, tests exécutés et résultats réels, budgets mesurés, anomalies et limites, décision nécessaire. Aucun « validé » sans preuve. Ne pas démarrer gate suivant sans accord pour les gates 00–03 ; ensuite validation par lots.
