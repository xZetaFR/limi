# Rapport Gate 01C — Passe artistique de la Salle 01 (démonstrateur photo)
Branche `feat/gate-01c-art-pass` (depuis `d083f6c`, avec la fusion de `docs/photo-system-demo`). 2026-12-01.
Cadre : Lot A de [PHOTO-SYSTEM-DEMO.md](../PHOTO-SYSTEM-DEMO.md), corriger l'existant. La mécanique photo (Lot B) n'est pas commencée.
Statut : **livré pour revue, non validé**.

## Comparatif avec REF-01
![REF-01 / Cam_REF01C](../../art/captures/gate-01c/compare/REF-01_vs_Cam_REF01C.png)
À gauche REF-01, à droite `Cam_REF01C`, la nouvelle caméra 16:9 en biais, alignée sur le regard au point d'apparition.

**Ce qui rapproche désormais de REF-01 :**
- plâtre beige ivoire et pierre claire, sans le gris-violet ;
- mosaïque sauge en bande basse et en rive ;
- grand arc qui cadre le fond (sa clé est descendue de 37 à 32) ;
- porte et deux grands cadres lisibles ;
- rives latérales en perspective ;
- alcôve droite avec l'escalier ;
- tuyaux dans la fosse ; bac et plante sur la rive.

**Ce qui reste en retrait :**
1. **Le biais vers la droite fait perdre la grande baie de gauche.** Avec un FOV vertical de 70°, la baie et l'escalier ne tiennent pas ensemble dans le cadre. J'ai privilégié l'escalier, comme le demande le document (« ne pas masquer l'escalier »). `Cam_REF01B`, dans l'axe, garde la baie.
2. **Le soleil laisse moins de taches au sol que dans REF-01.** Pas de GI ; le fill chaud compense sans les imiter.
3. **L'escalier se lit moins vite que la passerelle de REF-01.** Il est plus petit à l'image.
4. **Arêtes vives** sur les murs percés et les rives (seuls les arcs et les nez de rive sont adoucis).

## Vérification des 4 meshes de `d083f6c`
| Mesh | Orientation / cotes | Matériau | Collision |
|---|---|---|---|
| `LIMI_Rib` (arc) | droit, 48 × 41 × 3, chanfreins visibles | LIMI_Plaster, texture chargée | PreciseConvexDecomposition ; aucun blocage dans le passage d'après les chemins testés |
| `LIMI_Nosing` (nez de rive) | 0,45 × 1, étiré en longueur | LIMI_TileWater | rive praticable (Y 0) |
| `LIMI_Planter` (bac) | droit, Ø 2,8 | LIMI_Stone | solide |
| `LIMI_Plant` (plante) | droite, ne descend pas sous le sol | aplat vert, double face | aucune (décor) |

- **Textures PBR** : statut `ContentProvider:GetAssetFetchStatus = Success` pour les nouvelles cartes.
- **Piège** : une capture faite juste après un build peut partir avant le chargement des textures. La salle apparaît alors blanc-bleu, ce qui m'a induit en erreur une fois.
- **Remplacement Gate 01C** : l'arc est maintenant `LIMI_RibLow` (naissance 12, clé 32), nouvel asset `104414592558822`, approuvé par la modération.

## Lot A — point par point
| Demande | Fait |
|---|---|
| Caméra 16:9 en biais, ancienne baseline conservée | `Cam_REF01C` = regard du point d'apparition. `Cam_REF01B` et les caméras `Legacy` (Gate 01) sont conservées |
| Grandes baies rectangulaires sous grands arcs | 3 baies (8 et 9 de large) : rectangle vitré à petits bois, traverse de pierre, tympan plein sous l'arc |
| Rives latérales interrompues par des coupures infranchissables | rives gauche et droite de Z 20 à 23, puis **13 studs** de vide jusqu'à la sortie (voir les tests) |
| Réduire le mur du fond, rapprocher l'arc | 2ᵉ arc avancé de Z 44,5 à 38,5, et arcs abaissés (clé 32) |
| Sortie et deux grands cadres visibles | deux cadres de 6 × 7,5 (`Frame_PortalCandidate` à gauche, `Frame_Plain` à droite). Le 3ᵉ tirage « escalier » est retiré pour ne pas concurrencer l'escalier photographiable |
| Alcôve : escalier à palier qui franchit le vide, source inaccessible, sans vitrage | `Kit.StepBridge` : 4 marches de 0,75, un palier à +3, 4 marches, 20 × 5, garde-corps des deux côtés. Posé dans l'alcôve à Y 5, tag `Photographable`, `FragmentId = R01_Stair` |
| Matériaux ivoire, pierre lumineuse, moins de gris-violet et de turquoise | textures plâtre et pierre régénérées dans Blender (v2), plus le fill ci-dessous |
| Lumière directionnelle, fill chaud discret en A/B | [A sans fill](../../art/captures/gate-01c/ab/A_sans_fill.png) / [B retenu](../../art/captures/gate-01c/ab/B_fill_chaud.png) : ciel réduit (EnvironmentDiffuse 0,15), ambiance chaude, 3 PointLights chaudes invisibles dans la voûte, sans ombres. Ce n'est pas une GI |
| Biseaux Blender, plante, banc, tuyaux | arcs et nez de rive en mesh ; bac et plante ; banc ; tuyaux |

## Tests (Play Studio)
L'utilisateur a précisé que la démo sera vidéo, pas jouable : les tests de déplacement ont été arrêtés là.

| Test | Résultat |
|---|---|
| Chemin entrée → sortie sans photo (pathfinding) | **corrigé.** Le premier passage a trouvé deux raccourcis : (1) les appuis de fenêtre de 1,5 en épaisseur de mur (banc → appui → appui → sortie) ; (2) une rive à 11 studs de la sortie, franchie en saut avec élan. Après correction : `NoPath` |
| Portée de saut réelle | **mesurée** : de 9,3 à environ 11 studs avec élan. J'avais estimé 8,2 aux Gates 01 et 01B : cette estimation était fausse |
| Sauts avec élan depuis les rives (Z 23), 3 timings × 2 côtés | point le plus avancé à hauteur de rive : Z 33,3 ; la sortie est à 36. Toujours retombé dans la fosse |
| Accès à l'escalier source | `NoPath`. Saut depuis la rive droite : retombe dans le fond de l'alcôve |
| Remontée de la fosse et de l'alcôve | OK, par l'escalier de service, qui débouche maintenant sur la rive droite |
| Escalier posé en travers (clone de test à X −5 / 0 / +5) puis navigation vers la sortie | 3/3 OK |
| Performances | 59,8 FPS en moyenne (vsync), pire image 18,8 ms, 324 parts. Play solo Studio, viewport 1197×628 |

## Captures
- `art/captures/gate-01c/edit/` : toutes les caméras, plus `Cam_Stair` et `Cam_Materials`.
- `compare/` : REF-01 contre `Cam_REF01C`, et avant/après `Cam_REF01B`.
- `ab/` : comparaison du fill.

**Pas de 1920 × 1080.** `screen_capture` rend la taille du viewport Studio (1197 × 628 ici), et aucune API ne permet de l'imposer. Pour du 1080p, il faut agrandir la vue 3D de Studio à au moins 1920 × 1080, puis relancer `python tools/studio_mcp.py capture <dossier>`. Le comparatif est recadré en 16:9 (1116 × 628) sans agrandissement.

## Fichiers
- **Code** : `src/LIMIBuild/Room01.lua`, `Kit.lua` (`Tympanum`, `StepBridge`, arc bas), `MeshLibrary.lua`, `LightingPreset.lua`, `MaterialLibrary.lua` (nouveaux ids).
- **Blender** : `tools/meshes/limi_meshes.py`, `tools/materials/limi_materials.py` ; `art/meshes/LIMI_RibLow.glb`.
- **Tests** : `tools/playtest_room01c.py`, `tools/jumptest_gaps.py`.
- **Place Roblox** sauvegardée (version 7, note « Gate 01C »).

## Pour Gate 02 (non commencé)
- **Le tableau-portail montre une photo provisoire** (arcades). D'après le document, il doit montrer le même décor que la destination : il faudra le régénérer depuis la vraie petite scène de destination.
- **L'escalier pourrait être plus lisible** : plus grand ou plus contrasté. À juger sur la vidéo.
