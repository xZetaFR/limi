# Rapport Gate 02D — Viewmodel FPS : mains riggées, intégration et animations
Branche `feat/gate-02d-viewmodel-polish`, partie de `182ae85`. 2026-12-02. Claude Code via Blender MCP (Blender 5.3) et Roblox Studio MCP.
Statut : **livré pour validation finale**.
- Rien n'est fusionné dans main et Gate 03 n'est pas commencée.
- Je n'ai modifié ni l'appareil photo, ni la map, ni le moteur photographique (capture, classification, serveur), ni les portails, ni les collisions.

## Résumé
- Les capsules v4 sont remplacées par de **vraies mains riggées** (meshes skinnés, 18 os par main) faites dans Blender. Elles sont téléversées et intégrées dans Roblox. Les capsules restent disponibles en secours (`Config.Viewmodel.Hands = "Capsules"`).
- **Animations** : idle, pression de l'index, éjection physique, atteinte, saisie du coin, transport, maintien pendant la marche, placement, retour. Elles reposent sur des ressorts amortis et des trajectoires en arc, pas sur des interpolations linéaires entre poses. **La pince dans le vide a disparu.**
- **Recette** :
  - parcours complet rejoué avec les vraies commandes ;
  - enchaînements rapides testés ;
  - le tirage reste exactement dans la pince en mouvement (écart mesuré 0,0000 stud) ;
  - 60 FPS conservés.

## 1. Retouches du modèle (avant téléversement)
Source reproductible : [tools/meshes/limi_hands.py](../../tools/meshes/limi_hands.py). Fichier Blender : [art/blender/limi_hands.blend](../../art/blender/limi_hands.blend). Le rig existant est conservé (mêmes os, même méthode de poids).

| Demande | Réalisé |
|---|---|
| Doigts moins longs et moins fins | Longueurs réduites d'environ 8 %, rayons augmentés d'environ 9 %, bouts plus ronds |
| Pouce plus volumineux, creux à sa base | Rayons du pouce +5 % ; éminence thénar agrandie ; poids de la base du pouce **partagés avec la paume** (la thénar suit à moitié), ce qui supprime l'effondrement en flexion |
| Majeur droit contre la poignée | Prises recalculées par **enroulement naturel couplé** (phalanges proportionnelles 1 : 1,2 : 0,75) au lieu de l'IK seule, qui donnait des doigts en crochet. Le poignet est optimisé (6 ddl) pour garder l'index sur le déclencheur (0,11 cm) **sans pénétration** |
| Ongles, plis, articulations | Texture de détails 1024² **calculée sur la géométrie** (positions cuites par UV) : ongles avec liseré, plis de phalanges côté paume, petits plis dorsaux aux articulations, plis de la paume et du poignet. Une seule texture pour les deux mains (UV identiques en miroir) |

**Clipping avec l'appareil**, mesuré sur le maillage déformé des poses exportées (sommets à l'intérieur des volumes de l'appareil) :
- main droite : 0,12 cm au pire, auriculaire, contact avec la poignée ;
- main gauche : 0 ;
- pince sur le tirage : 0,05 cm (contact pouce/index).

Une passe anti-clipping est intégrée à l'export : les doigts se déplient par pas de 1,5° et la cible du pouce recule hors de la face arrière.

Planches Blender finales (vue FPS composée sur capture Roblox, plus 4 vues extérieures) dans [art/captures/gate-02d/blender/](../../art/captures/gate-02d/blender/) :
- `pose_p1_planche.png` : deux mains ;
- `pose_p2_planche.png` : index sur le déclencheur ;
- `pose_p3_planche.png` : pince à l'éjection ;
- `pose_p4_planche.png` : tirage tenu ;
- `modele_mains_planche.png` : modèle seul, gros plan des ongles.

Les planches de l'étape 1 sont conservées dans [etape1/](../../art/captures/gate-02d/etape1/).

## 2. Téléversement et intégration
### Asset
- **`LIMI_HandsV5` = 108871185817889**, Approved. Il est consigné dans `art/roblox_assets.json`.
- **Un seul asset**, publié en 3 révisions plutôt qu'en 3 assets, pour éviter les doublons :
  1. Révision 1 : les deux mains avaient des os de mêmes noms, et **l'importeur Roblox a fusionné les deux squelettes** (un `Forearm` avec deux `Hand`, doigts mélangés). Ce défaut est constaté dans Studio.
  2. Révision 2 : os suffixés `_R` / `_L`.
  3. Révision 3 : normales des manches retournées. Elles pointaient vers l'intérieur et Roblox masquait les manches. **C'est la révision finale.**
- L'importeur a créé automatiquement une texture (Image) à partir du GLB.

### Préparation des gabarits
Script : `tools/setup_photo_assets.lua`. Le GLB brut est rangé dans `ServerStorage/LIMIAssets/LIMI_HandsV5`. Le script produit `ReplicatedStorage/PhotoSystem/Assets/HandR` et `HandL` :
- chaque main devient un modèle autonome (RootPart, son squelette, ses maillages) ;
- échelle 1:28 (les os suivent `ScaleTo`, ce qui est vérifié) ;
- pièces ancrées, sans collision ni ombre ;
- **peau mate** via une SurfaceAppearance portant la texture de détails, au lieu du SmoothPlastic très brillant de l'import ;
- manches graphite en Fabric.

Republier : `python tools/upload_hands.py` (nouvelle révision, insertion, préparation).

### Code
- `Client/Viewmodel.lua` choisit les mains riggées ou le secours v4 (`ViewmodelCapsules.lua`, inchangé, avec `HandRig.lua`).
- `Client/ViewmodelRigged.lua` (nouveau) :
  - pilote les os par `Bone.Transform` ;
  - place chaque main par le repère de son os racine.
- `Client/HandPoses.lua` est **généré** par Blender (`export_poses_lua`). Il contient :
  - les rotations locales des os pour 7 poses (R : Grip, Press ; L : Grip, Reach, PinchOpen, Pinch, Release) ;
  - les repères des prises.

  Les repères d'os Roblox correspondent à ceux de Blender (axe Y le long de l'os), donc les poses se transfèrent directement.

### Vérification statique dans Roblox
Les vues sont faites avec le moteur Roblox, en mode Edit, à l'échelle ×4 autour de l'œil via `Model:ScaleTo` (projection identique, os compris).
- [roblox/fps_poses.png](../../art/captures/gate-02d/roblox/fps_poses.png) : repos, visée, déclenchement, éjection à mi-course, pince, maintien.
- [roblox/gros_plans_angles.png](../../art/captures/gate-02d/roblox/gros_plans_angles.png) : face, côté, dessus. On y vérifie la prise, la pince et l'absence de clipping visible.

## 3. Animations
Toutes sont dans `ViewmodelRigged.lua`.

| Animation | Réalisation |
|---|---|
| Poids de l'appareil | Ressort amorti (ζ = 0,78) sur la position et la rotation : léger dépassement à chaque changement d'état, inertie à la souris, balancement de marche avec roulis |
| Idle | Respiration très lente (2 mm, moins de 0,3°) et micro-flexion désynchronisée des doigts (±1,2°) |
| Pression du déclencheur | En visée, l'appareil reste en bas d'écran et l'index se pose à mi-course. Au clic, l'index presse en 0,06 s, le bouton s'enfonce et l'appareil recule (impulsion du ressort). L'index reste enfoncé pendant la prise (vue masquée) puis se relève |
| Éjection physique | Le tirage monte par la fente du dessus (ease-out) ; légère vibration du moteur |
| Atteinte | La main quitte le boîtier en arc côté joueur, s'ouvre (Reach) puis se prépare (PinchOpen), en suivant le coin du tirage qui sort |
| Saisie | La pince se referme **sur le coin** en 0,1 s, seulement une fois la main arrivée |
| Transport et maintien | La **main** porte le tirage : elle l'extrait de la fente puis l'amène en position tenue sur ressort. **Le tirage est calculé depuis la main** : il ne peut ni glisser, ni flotter, ni traverser la main |
| Placement | Les doigts s'ouvrent sur place (0,14 s) pendant que le tirage part vers sa cible |
| Retour | Arc côté joueur ; la main ne se referme qu'**en arrivant** sur le boîtier. **Plus de pince dans le vide** |
| Rangement ou annulation | Même chorégraphie de lâcher et de retour |

## 4. Interface
- Les indications et messages sont dans une **petite pastille sombre translucide** (opacité 38 %), avec un texte ivoire. Ils restent lisibles sur fond clair comme sombre : [roblox/ui_indications_gros_plan.png](../../art/captures/gate-02d/roblox/ui_indications_gros_plan.png).
- Les coins du viseur ont un liseré sombre de 1 px.
- La pastille est masquée quand il n'y a pas de texte.
- Pas de nouveau HUD.

## 5. Recette (testé en Play, Studio au premier plan)
- **Parcours réel aux commandes** (`tools/manual_run.py`, entrées clavier et souris uniquement) : escalier posé et traversé, tableau photographié (Portal, visible = 1), portail posé et traversé (`cross=ok`), mur de la cour posé et bloquant. Vidéo **60 FPS avec son** : [play/manual_run.mp4](../../art/captures/gate-02d/play/manual_run.mp4) (66,6 s). Voir aussi la [planche](../../art/captures/gate-02d/play/planche_manual_run.png) et les [stills](../../art/captures/gate-02d/play/stills/).
- **Enchaînements rapides** (`tools/anim_stress.py`, harnais API) : visée basculée 4 fois, annulation pendant l'éjection, deux prises successives, marche et rotation en tenant le tirage, aperçu et maintien basculés 3 fois, rangement. Résultats :
  - aucune erreur console ;
  - **écart coin du tirage ↔ pince = 0,0000 stud** sur tous les échantillons, y compris en marche ;
  - main gauche revenue exactement sur sa prise (0,0000) après rangement.

  Fichiers : [anim_stress.json](../../art/captures/gate-02d/play/anim_stress.json) et sa vidéo.
- **Avant / après**, rendu Roblox : [roblox/comparaison_avant_apres.png](../../art/captures/gate-02d/roblox/comparaison_avant_apres.png). En haut les capsules v4, en bas les mains riggées v5.

## 6. Performances après intégration
Mesures sur 5 s, viewport 1197×628, Studio au premier plan ; fichier [play/perf.json](../../art/captures/gate-02d/play/perf.json).

Machine : i5-11400H, RTX 3050 Laptop, 16 Go.

| Scène | FPS | p95 ms | p99 ms | max ms |
|---|---|---|---|---|
| Galerie sans portail | 59,8 | 17,67 | 18,35 | 19,3 |
| Un portail visible | 59,8 | 18,00 | 18,37 | 18,8 |
| Deux portails visibles | 59,8 | 17,75 | 18,20 | 18,5 |
| Traversée | 59,8 | 17,81 | 18,17 | 18,4 |
| Cour | 59,8 | 17,73 | 18,27 | 18,7 |

Les chiffres sont identiques à ceux de Gate 02C. Studio plafonne à 60 FPS, donc la marge au-delà n'est pas mesurée. Coût géométrique : environ 11 000 triangles par main (main et manche), 36 os animés par image.

## Défauts et limites restants
| Point | Statut / impact |
|---|---|
| Légères coutures de texture aux bords d'îlots UV sur les doigts | Visibles seulement en très gros plan extérieur, pas en vue FPS |
| Pas de carte de normales : ongles et plis sont en couleur seulement, ce qui donne une stylisation plate | Choix de robustesse (pas de problème de tangentes avec la main miroir) |
| Auriculaire droit : contact de 0,12 cm dans la poignée | Invisible en jeu |
| En visée, l'appareil est désormais visible en bas d'écran (dessus et index), hors de la zone de cadrage | Changement de présentation volontaire, pour rendre la pression de l'index visible. La capture masque toujours le viewmodel |
| Pendant la prise (environ 0,5 s), le viewmodel est masqué : on voit la pression avant et le relâchement après, pas l'instant du clic | Contrainte du moteur de capture, non modifié |
| Annulation pendant l'éjection : le contrôleur l'ignore (l'éjection se termine) | Comportement existant du contrôleur, non modifié |
| Pinces et prises calculées pour la taille de tirage configurée (0,31 × 0,38 stud) | Une autre taille demande de régénérer les poses (script Blender) |
| Textures chargées de façon asynchrone : en mode Edit, les mains peuvent apparaître blanches à la première image | Préchargement ajouté côté client ; pas constaté en Play |
| Révisions 1 et 2 de l'asset | Révisions obsolètes du même asset, pas des assets supplémentaires |
| Expérience publiée privée, autres machines | Non testé |

## Livraison
- Place sauvegardée, version indiquée dans STATUS.
- Commit poussé sur `feat/gate-02d-viewmodel-polish`.
- Arrêt pour validation finale. Gate 03 non commencée.
