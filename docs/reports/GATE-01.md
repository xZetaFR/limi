# Rapport Gate 01 — Salle 01 « Galerie des tirages » (fondation)
Branche `feat/gate-01-room-01-foundation` · 2026-11-30 · Claude Code via Roblox Studio MCP.
Statut : **livré pour revue, non validé**. Aucune image REF-01 approuvée n'existe dans le dépôt. La comparaison porte donc sur les intentions écrites (ROOM-01, ART-DIRECTION, plan SVG).

## Ce qui a été fait
- **Salle 01 générée dans Studio** (`Workspace/Environment/Room01`), place locale `LIMINAL.rbxl` sauvegardée. Elle comprend :
  - entrée avec vestibule de raccord ;
  - fosse sèche carrelée de 16 studs ;
  - plateforme de sortie ;
  - portail profond cintré, vraie porte ouverte et couloir à puits de jour ;
  - alcôve latérale vitrée contenant la passerelle source 20 × 5 ;
  - claire-voie haute à gauche ;
  - cimaise de niches cintrées avec tirages ;
  - plinthe vert d'eau continue avec l'habillage de fosse ;
  - garde-corps fins ;
  - plafond à poutres sur trame 8.
- **Générateur déterministe versionné** (`src/LIMIBuild/`). La salle n'est pas modelée à la main : elle est reconstruite à l'identique par `require(ServerStorage.LIMIBuild.Build).Run()`.
- **Kit v0** (`Kit.lua`), 15 modules paramétriques. Leurs conventions de pivot sont documentées en tête de fichier.

| Demandé | Module |
|---|---|
| mur plein / avec ouverture | `Wall`, `WallOpening` |
| pilier | `Pilaster` |
| arche | `Arch` (plein cintre, CSG, franchissable), `ArchNiche` |
| dalle / sol | `Floor` (calepinage + joints), `Slab` |
| plafond | `Ceiling` (poutres explicites) |
| porte / encadrement | `DoorFrame`, `DoorLeaf` (pivot sur paumelles) |
| marche | `Step`, `Stair` |
| rampe / garde-corps | `Railing` (garde-corps ; pas de rampe inclinée, inutile ici) |
| passerelle | `Catwalk` |
| en plus | `TileBand`, `Glazing`, `WindowMullions`, `Print` |

- **Matériaux réutilisables** (`Palette.lua`) : un rôle = une finition, matériaux natifs Roblox uniquement, aucune ressource tierce. Chaque pièce porte l'attribut `Finish`.
- **Lumière** (`LightingPreset.lua`) : un soleil unique de matin, bas (~10°), venant de la gauche du joueur. Il entre par la claire-voie et rase le mur droit et la passerelle.
  - Le DepthOfField du gabarit a été supprimé.
  - Bloom, atmosphère et étalonnage restent très légers.
- **Préparation à la mécanique photo**, sans l'implémenter :
  - `Room01/Fragments/Fragment_Catwalk` est séparé de l'architecture. Il porte le tag `Photographable` et les attributs `FragmentId`, `SpanRequired=16`, `OverlapPerSide=2`. Ses appuis (corbeaux) restent dans l'architecture.
  - Les garde-corps des rives sont ouverts sur 16 studs au centre pour permettre la pose.
  - `Gameplay/ExitThreshold` porte le tag `RoomExit` (`LeadsTo=Room02`).
  - Le vitrage n'est pas tagué : la capture future devra ne cloner que les éléments `Photographable`.
- **Caméras de référence** `Room01/Markers/Cam_*` : mêmes cadrages d'une itération à l'autre (exigence du rapport standard).
- **Cadre FPS minimal** pour juger l'échelle : `CameraMode=LockFirstPerson`, FOV 70, spawn orienté vers la sortie.
- **Outil** `tools/studio_mcp.py` (sync / build / capture via le MCP officiel, sans Rojo).

## Hiérarchie
```
Workspace/Environment/Room01            (attributs RoomId, PitSpan, CatwalkLength…)
  Architecture/{Shell, Walls, Pit, Alcove, ExitPortal, Ceiling, Details}
  Gallery      tirages + plaque « 02 » (décor, sans collision ni requête)
  Fragments    Fragment_Catwalk [Photographable]
  Gameplay     Spawn_Room01, ExitThreshold [RoomExit]
  Markers      Cam_REF01, Cam_Edge, Cam_Catwalk, Cam_Exit, Cam_Reverse, Cam_Pit
ServerStorage/LIMIBuild                 sources du générateur (copie de src/)
```
548 parts et 11 unions (niches et arches en CSG, une niche générée puis clonée).

## Tests réellement exécutés (Play Studio)
| Test | Résultat |
|---|---|
| Hauteur d'œil R15, LockFirstPerson | caméra à **4,23** studs du sol ; marqueurs recalés à 4,25 |
| Spawn | regard vers +Z (sortie), vérifié en Play |
| Chute dans la fosse puis navigation vers l'entrée | **OK** : remontée par l'escalier de service, aucune mort |
| Atteindre la sortie sans pont | **impossible** (pathfinding : aucune route) |
| Clone de la passerelle posé en travers à X −5 / 0 / +5, puis navigation vers la sortie | **3/3 OK** (16 studs franchis, 2 de recouvrement) |

Ces tests sont automatisés (pathfinding + téléportation). Ils ne couvrent pas :
- un saut manuel au-dessus du vide (16 studs, contre une portée calculée d'environ 8 avec les réglages par défaut) ;
- un saut à contrôle aérien vers l'alcôve, désormais bloqué par le vitrage.

Aucune mesure de FPS ni de mémoire n'a été faite.

## Captures (`art/captures/gate-01/`, caméras des marqueurs, mode Edit, sans HUD)
- `Cam_REF01.png` : vue FPS depuis l'entrée. On y voit ensemble la sortie dans l'axe, le vide, la passerelle derrière le vitrage à droite et la claire-voie à gauche.
- `Cam_Edge.png` : bord de fosse, lecture de la profondeur et de la passerelle.
- `Cam_Catwalk.png` : cadrage oblique de la passerelle, celui qu'aurait la future photo.
- `Cam_Exit.png` : portail profond, porte ouverte, couloir clair.
- `Cam_Reverse.png` : contrechamp vers l'entrée.
- `Cam_Pit.png` : fond de fosse et escalier de service.

## Comparaison avec les intentions
| Intention (docs) | État |
|---|---|
| Sortie visible dès l'entrée, centrée, vraie porte en retrait profond | ✔ lisible dans l'axe, porte ouverte sur un couloir lumineux |
| Passerelle latérale ~20 × 5, cadrable depuis l'entrée, sans accès direct à la sortie | ✔ entière dans REF01, lue comme un pont grâce au vide sous le tablier ; alcôve séparée par un vitrage |
| Vide central lisible | ◐ évident depuis le bord ; depuis REF01, on lit surtout la paroi carrelée opposée et les garde-corps, moins la profondeur |
| Fenêtre haute à gauche, lumière rasante | ✔ ; les bandes de soleil sur le mur droit et la passerelle sont l'élément le plus réussi |
| Murs ivoire, bande vert d'eau, palette ~70/25/5 | ✔ ; terre cuite limitée à la plaque « 02 » |
| Matériaux simples mais premium, pierre claire au premier plan | ◐ propre et sobre, mais encore « rendu » : sol uni, joints fins, sans grain de pierre |
| Arêtes légèrement adoucies | ✘ primitives à arêtes vives |
| Pas de studs, de DOF, de HUD ni de saleté | ✔ |
| Une forme dominante | ◐ le portail cintré tient l'axe, mais reste petit à 60 studs ; la nef reste une boîte régulière |

## Ce qui reste faible ou approximatif
1. **Pas de REF-01** : la DA est jugée contre du texte, pas contre une image approuvée.
2. **Sol** : A/B sur Marble, Limestone, Sandstone, Concrete, Slate et finition lisse.
   - Les textures natives paraissent tachées ou nuageuses à hauteur FPS.
   - J'ai retenu la finition lisse avec joints, la plus sobre.
   - Une vraie pierre satinée exigera un MaterialVariant avec nos propres textures.
   - Les murs sont aussi en finition lisse, car le Plaster natif paraît sale.
3. **Vitrage de l'alcôve** : barrière robuste, mais il donne un peu un air de vitrine commerciale et s'interpose entre l'œil et le fragment. C'est une décision à valider ; voir les alternatives plus bas.
4. **Arêtes vives** partout, plafond à poutres un peu lourd, tirages réduits à des aplats provisoires.
5. **Profondeur de la fosse** peu lisible depuis l'entrée (voir la ligne ◐ ci-dessus).
6. **Couloir de sortie en impasse** : simple placeholder vers la salle 02.
7. **`Lighting.Technology`** n'est pas modifiable par script (capacité refusée). Il faut vérifier à la main qu'il est sur **Future** dans Studio. Les ombres douces visibles le suggèrent, sans le prouver.
8. **Performance non mesurée** (548 parts, 11 unions ; a priori modeste).

## Problèmes rencontrés
- **MCP Studio non déclaré pour ce dossier** dans la config Claude Code. Je l'ai piloté via son exécutable stdio (`tools/studio_mcp.py`). Pour la suite, ajouter `Roblox_Studio` aux serveurs MCP de ce projet.
- **Orientation** : Roblox est main droite ; face à +Z, la gauche du joueur est +X. La première passe était inversée. La conversion est maintenant centralisée dans `Room01.toWorld`.
- **CSG** : `SubtractAsync` exige des pièces dans le DataModel ; je passe par un conteneur temporaire.
- **Le spawn regardait le mur d'entrée** ; corrigé et vérifié en Play.
- **Une connexion MCP transitoire** a échoué une fois ; l'outil fait maintenant des tentatives répétées.

## Recommandations (dans cet ordre)
1. **Revue des captures** et décision sur deux points :
   - (a) Vitrage, ou passerelle surélevée d'environ 6 studs et ouverte. Sans vitre, c'est plus pur, mais la future pose demandera un décalage vertical.
   - (b) Agrandir le portail de sortie (14–16 de large) pour en faire la vraie forme dominante.
2. **Produire et valider REF-01** (image cible), puis refaire Cam_REF01 avec la même caméra pour comparer.
3. **Mini-lot Blender**, seulement si (2) le confirme : arête biseautée pour les murs, pilastres et nez de dalle, plus 2 MaterialVariants maison (pierre satinée, plâtre mat) à textures propres et licence connue.
4. **Lumière** : verrouiller Future, puis tester un deuxième horaire (soleil un peu plus haut) pour éclairer davantage le sol du premier plan.
5. **Gate 02 seulement après accord** : spike photo T1–T3 dans une copie de la salle. La structure `Fragments` et les tags sont prêts.
